"""
Lambda: consumer (trigger SQS FIFO)
Recibe mensajes de la cola SQS FIFO que provienen del topic SNS FIFO.
Implementa partial batch response (batchItemFailures) para que solo los mensajes
fallidos sean reintentados, sin afectar a los exitosos del mismo batch.
"""
import json
import logging

logger = logging.getLogger()
logger.setLevel(logging.INFO)


def lambda_handler(event, context):
    records = event.get("Records", [])
    total = len(records)
    failures = []

    logger.info("Batch received | total=%d", total)

    for index, record in enumerate(records, start=1):
        message_id = record["messageId"]
        try:
            # El mensaje llega envuelto en el sobre SNS (raw_message_delivery=false):
            # record["body"] → JSON con campo "Message" que contiene el payload real
            envelope = json.loads(record["body"])
            payload = json.loads(envelope["Message"])

            logger.info(
                "Processing | index=%d/%d message_id=%s event=%s email=%s firstName=%s",
                index,
                total,
                message_id,
                payload.get("event"),
                payload.get("email"),
                payload.get("firstName"),
            )

            _process(payload)

        except Exception:
            logger.exception("Failed to process message | message_id=%s", message_id)
            failures.append({"itemIdentifier": message_id})

    logger.info(
        "Batch completed | success=%d failed=%d",
        total - len(failures),
        len(failures),
    )

    # Partial batch response: solo los mensajes en batchItemFailures se reintentan
    return {"batchItemFailures": failures}


def _process(payload: dict) -> None:
    """
    Lógica de negocio para un usuario registrado.
    Aquí se puede extender: enviar email de bienvenida, llamar a un CRM, etc.
    """
    event_type = payload.get("event")
    email = payload.get("email")

    if event_type != "USER_REGISTERED":
        logger.warning("Unknown event type | event=%s — skipping", event_type)
        return

    logger.info(
        "User registered event processed successfully | email=%s firstName=%s lastName=%s dateBirth=%s",
        email,
        payload.get("firstName"),
        payload.get("lastName"),
        payload.get("dateBirth"),
    )
    # TODO: agregar lógica de negocio adicional (p.ej. envío de correo de bienvenida)
