"""
Lambda: validation request
Flujo:
  POST /register → API GW → esta Lambda
  (1) Valida el body (email, firstName, lastName, dateBirth)
  (2) INSERT en DynamoDB  PK=USER#{email}  SK={dateBirth}
  (3) PUSH al topic SNS FIFO
  → retorna 200 {"message": "User registered", "email": ...}
"""
import json
import logging
import os
import re
from datetime import datetime, timezone

import boto3
from botocore.exceptions import ClientError

logger = logging.getLogger()
logger.setLevel(logging.INFO)

# Clientes inicializados fuera del handler para reutilización entre invocaciones (warm starts)
dynamodb = boto3.client("dynamodb")
sns = boto3.client("sns")

TABLE_NAME = os.environ["TABLE_NAME"]
SNS_TOPIC_ARN = os.environ["SNS_TOPIC_ARN"]

EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
MIN_LEN = 5


def lambda_handler(event, context):
    if event.get("httpMethod") != "POST" or event.get("path") != "/register":
        return _response(404, {"error": "Not found"})

    try:
        body = json.loads(event.get("body") or "{}")
    except json.JSONDecodeError:
        return _response(400, {"error": "Invalid JSON body"})

    errors = _validate(body)
    if errors:
        logger.warning("Validation failed | errors=%s", errors)
        return _response(400, {"errors": errors})

    email = body["email"].strip().lower()
    date_birth = body["dateBirth"].strip()

    # (1) INSERT user → DynamoDB (PK USER#{email}, SK {dateBirth})
    try:
        dynamodb.put_item(
            TableName=TABLE_NAME,
            Item={
                "PK":        {"S": f"USER#{email}"},
                "SK":        {"S": date_birth},
                "email":     {"S": email},
                "firstName": {"S": body["firstName"].strip()},
                "lastName":  {"S": body["lastName"].strip()},
                "dateBirth": {"S": date_birth},
                "createdAt": {"S": datetime.now(timezone.utc).isoformat()},
            },
            # Garantía de idempotencia: no sobreescribir un usuario ya registrado
            ConditionExpression="attribute_not_exists(PK)",
        )
        logger.info("User inserted | email=%s", email)
    except ClientError as exc:
        code = exc.response["Error"]["Code"]
        if code == "ConditionalCheckFailedException":
            return _response(409, {"error": "User already registered"})
        logger.exception("DynamoDB put_item error | code=%s", code)
        return _response(500, {"error": "Could not persist user"})

    # (2) PUSH → SNS FIFO Topic
    dedup_id = f"{email}#{date_birth}"
    payload = {
        "event":     "USER_REGISTERED",
        "email":     email,
        "firstName": body["firstName"].strip(),
        "lastName":  body["lastName"].strip(),
        "dateBirth": date_birth,
    }
    message = json.dumps(payload)

    logger.info(
        "SNS publish attempt | topic_arn=%s group_id=%s dedup_id=%s payload=%s",
        SNS_TOPIC_ARN,
        "user-registration",
        dedup_id,
        message,
    )

    try:
        response = sns.publish(
            TopicArn=SNS_TOPIC_ARN,
            Message=message,
            MessageGroupId="user-registration",
            # Deduplication por email+fechaNacimiento para evitar doble procesamiento
            MessageDeduplicationId=dedup_id,
        )
        logger.info(
            "SNS publish success | message_id=%s topic_arn=%s email=%s event=%s",
            response["MessageId"],
            SNS_TOPIC_ARN,
            email,
            payload["event"],
        )
    except ClientError:
        logger.exception(
            "SNS publish error | topic_arn=%s email=%s dedup_id=%s",
            SNS_TOPIC_ARN,
            email,
            dedup_id,
        )
        # El usuario ya fue persistido en DynamoDB; devolvemos éxito igualmente
        # (el downstream puede recuperarse via reintentos o auditoría)
        return _response(200, {"message": "User registered (notification pending)", "email": email})

    return _response(200, {"message": "User registered", "email": email})


# ─── Validaciones ─────────────────────────────────────────────────────────────

def _validate(body: dict) -> list:
    """Valida los campos del body. Retorna lista de mensajes de error (vacía = OK)."""
    errors = []

    # email: obligatorio, formato válido, min 5 caracteres
    email = (body.get("email") or "").strip()
    if not email:
        errors.append("email is required")
    elif len(email) < MIN_LEN:
        errors.append("email must have at least 5 characters")
    elif not EMAIL_RE.match(email):
        errors.append("email must be a valid email address")

    # firstName: obligatorio, min 5 caracteres
    for field in ("firstName", "lastName"):
        value = (body.get(field) or "").strip()
        if not value:
            errors.append(f"{field} is required")
        elif len(value) < MIN_LEN:
            errors.append(f"{field} must have at least 5 characters")

    # dateBirth: obligatorio, formato dd-mm-YYYY, mayor de 18 años
    date_birth = (body.get("dateBirth") or "").strip()
    if not date_birth:
        errors.append("dateBirth is required")
    else:
        try:
            dob = datetime.strptime(date_birth, "%d-%m-%Y").date()
            if _age(dob) < 18:
                errors.append("user must be at least 18 years old")
        except ValueError:
            errors.append("dateBirth must follow the format dd-mm-YYYY")

    return errors


def _age(dob) -> int:
    """Calcula la edad en años completos a partir de la fecha de nacimiento."""
    today = datetime.now(timezone.utc).date()
    return today.year - dob.year - ((today.month, today.day) < (dob.month, dob.day))


def _response(status_code: int, body: dict) -> dict:
    return {
        "statusCode": status_code,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body),
    }
