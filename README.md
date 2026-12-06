# Lab 16 — Arquitectura Serverless de Registro de Usuarios

Infraestructura declarada en Terraform (módulos reutilizables, backend remoto S3).

## Arquitectura

```
Actor ──POST /register──▶ API Gateway ──▶ Lambda validation
                                               │
                              ┌────────────────┴────────────────────┐
                              ▼ (1) INSERT                           ▼ (2) PUSH
                         DynamoDB users                        SNS FIFO Topic
                     PK: USER#{email}                               │
                     SK: {dateBirth}                           suscriptor
                                                                     │
                                                              SQS FIFO Queue
                                                                     │
                                                            trigger invocation
                                                                     │
                                                             Lambda consumer
Actor ◀──200 OK user register──────────────────────────────────────────────────
```

## La URL final del endpoint publicado en API Gateway.

Se obtiene como output tras ejecutar `terraform apply`:

```bash
terraform output -raw invoke_url
# https://<api-id>.execute-api.<region>.amazonaws.com/dev/register
```

## Qué recursos se han creado con Terraform.

| Recurso Terraform | Nombre en AWS | Descripción |
|---|---|---|
| `aws_api_gateway_rest_api` | `lab16-iac-dev-api` | REST API que expone el endpoint `POST /register` |
| `aws_api_gateway_resource` | `/register` | Ruta del recurso dentro de la API Gateway |
| `aws_api_gateway_method` | `POST /register` | Método HTTP que acepta las peticiones de registro |
| `aws_api_gateway_integration` | — | Integración AWS_PROXY que enruta cada request a la Lambda de validación |
| `aws_api_gateway_deployment` | — | Snapshot desplegable de la configuración de la API |
| `aws_api_gateway_stage` | `dev` | Stage activo; expone la `invoke_url` pública |
| `aws_lambda_permission` | — | Autoriza a API Gateway invocar la Lambda de validación |
| `aws_lambda_function` | `lab16-iac-dev-validation` | Lambda que valida el body, inserta en DynamoDB y publica en SNS |
| `aws_lambda_function` | `lab16-iac-dev-consumer` | Lambda que procesa los mensajes recibidos desde la cola SQS FIFO |
| `aws_lambda_event_source_mapping` | — | Trigger que conecta la cola SQS con la Lambda consumer |
| `aws_cloudwatch_log_group` | `/aws/lambda/lab16-iac-dev-validation` | Logs de la Lambda de validación (retención 14 días) |
| `aws_cloudwatch_log_group` | `/aws/lambda/lab16-iac-dev-consumer` | Logs de la Lambda consumer (retención 14 días) |
| `aws_dynamodb_table` | `lab16-iac-dev-users` | Tabla de usuarios; PK `USER#{email}`, SK `{dateBirth}`; SSE y PITR habilitados |
| `aws_sns_topic` | `lab16-iac-dev-registration.fifo` | Topic SNS FIFO cifrado (KMS) que recibe el evento `USER_REGISTERED` |
| `aws_sns_topic_subscription` | — | Suscripción que enruta mensajes del topic SNS a la cola SQS |
| `aws_sqs_queue` | `lab16-iac-dev-registration.fifo` | Cola SQS FIFO cifrada (SSE); buffer entre SNS y la Lambda consumer |
| `aws_sqs_queue_policy` | — | Política que restringe el acceso a la cola exclusivamente al topic SNS |
| `aws_s3_bucket` | `lab16-iac-tfstate-<suffix>` | Bucket S3 (cifrado, versionado) que almacena el estado de Terraform |

## Requisitos previos

| Herramienta | Versión mínima |
|---|---|
| Terraform | ≥ 1.9.0 |
| AWS CLI | ≥ 2.x |
| Python | 3.12 (boto3 incluido en el runtime Lambda) |

```bash
# Verificar
terraform version
aws --version
aws sts get-caller-identity   # confirma que el perfil/rol tiene permisos
```

---

## Paso a paso de despliegue

### Paso 1 — Bootstrap del backend remoto (una sola vez)

Crea el bucket S3 (cifrado, versionado) para almacenar el estado de Terraform.

```bash
cd lab16/bootstrap
terraform init
terraform apply
```

Al finalizar, Terraform muestra los outputs. Copia el fragmento `backend_config_snippet`:

```
backend_config_snippet = <<EOT
  backend "s3" {
    bucket  = "lab16-iac-tfstate-a1b2c3d4"
    key     = "lab16/infra/terraform.tfstate"
    region  = "eu-west-1"
    encrypt = true
  }
EOT
```

### Paso 2 — Configurar el backend en infra/

Edita `infra/versions.tf` y reemplaza el placeholder con el valor del paso 1:

```hcl
backend "s3" {
  bucket  = "lab16-iac-tfstate-a1b2c3d4"   # <-- output tfstate_bucket
  key     = "lab16/infra/terraform.tfstate"
  region  = "eu-west-1"
  encrypt = true
}
```

### Paso 3 — Desplegar la infraestructura principal

```bash
cd ../infra
terraform init                                  # inicializa backend remoto S3
terraform fmt -recursive                        # formatea el código
terraform validate                              # valida la sintaxis
terraform plan  -var-file=terraform.tfvars      # previsualiza los cambios
terraform apply -var-file=terraform.tfvars      # despliega
```

Al finalizar `apply`, Terraform muestra todos los outputs, incluyendo `invoke_url`.

### Paso 4 — Probar el endpoint

```bash
INVOKE_URL=$(terraform output -raw invoke_url)

# ✅ Caso exitoso (200 OK)
curl -s -X POST "$INVOKE_URL" \
  -H "Content-Type: application/json" \
  -d '{
    "email":     "juan.perez@example.com",
    "firstName": "Juanp",
    "lastName":  "Perezz",
    "dateBirth": "10-05-1990"
  }' | jq .

# ❌ Validación fallida — email inválido (400)
curl -s -X POST "$INVOKE_URL" \
  -H "Content-Type: application/json" \
  -d '{"email":"bad","firstName":"Juanp","lastName":"Perezz","dateBirth":"10-05-1990"}' | jq .

# ❌ Validación fallida — menor de edad (400)
curl -s -X POST "$INVOKE_URL" \
  -H "Content-Type: application/json" \
  -d '{"email":"juan.perez@example.com","firstName":"Juanp","lastName":"Perezz","dateBirth":"10-05-2015"}' | jq .

# ❌ Validación fallida — firstName < 5 chars (400)
curl -s -X POST "$INVOKE_URL" \
  -H "Content-Type: application/json" \
  -d '{"email":"juan.perez@example.com","firstName":"Juan","lastName":"Perezz","dateBirth":"10-05-1990"}' | jq .

# ❌ Usuario duplicado (409) — repetir el request exitoso
curl -s -X POST "$INVOKE_URL" \
  -H "Content-Type: application/json" \
  -d '{"email":"juan.perez@example.com","firstName":"Juanp","lastName":"Perezz","dateBirth":"10-05-1990"}' | jq .
```

### Paso 5 — Verificar en AWS

```bash
TABLE=$(terraform output -raw dynamodb_table_name)

# Ver el item insertado en DynamoDB
aws dynamodb get-item \
  --table-name "$TABLE" \
  --key '{"PK":{"S":"USER#juan.perez@example.com"},"SK":{"S":"10-05-1990"}}'

# Ver logs de la Lambda de validación
LOG_GROUP=$(terraform output -raw validation_log_group)
aws logs tail "$LOG_GROUP" --follow

# Ver logs de la Lambda consumer
CONSUMER_LOG=$(terraform output -raw consumer_log_group)
aws logs tail "$CONSUMER_LOG" --follow
```

### Paso 6 — Limpieza

```bash
# Destruir infraestructura principal
cd lab16/infra
terraform destroy -var-file=terraform.tfvars

# Destruir bootstrap (vaciar el bucket antes si tiene versiones)
cd ../bootstrap
aws s3 rm s3://$(terraform output -raw tfstate_bucket) --recursive
terraform destroy
```

---

## Estructura del proyecto

```
lab16/
├── .gitignore
├── README.md
├── bootstrap/              # Crea el backend S3 + tabla de locks (una sola vez)
│   ├── versions.tf
│   ├── main.tf
│   └── outputs.tf
└── infra/                  # Infraestructura principal
    ├── versions.tf         # Versiones + backend S3
    ├── providers.tf        # Provider AWS + default_tags
    ├── variables.tf              # Variables del proyecto
    ├── terraform.tfvars          # Valores reales — NO versionado (.gitignore)
    ├── terraform.tfvars.example  # Plantilla de variables — sí versionado
    ├── main.tf                   # Composición de módulos
    ├── outputs.tf          # Outputs exportados (invoke_url, etc.)
    ├── src/
    │   ├── validation/handler.py   # Lambda: validación + DynamoDB + SNS
    │   └── consumer/handler.py     # Lambda: consumer SQS FIFO
    └── modules/
        ├── dynamodb/       # Tabla DynamoDB (SSE, PITR)
        ├── sns_fifo/       # Topic SNS FIFO (KMS)
        ├── sqs_fifo/       # Cola SQS FIFO + suscripción SNS + policy
        ├── lambda/         # Módulo genérico: zip, función, IAM, logs, event source
        └── api_gateway/    # REST API + /register POST + deployment/stage
```

## Seguridad aplicada

| Control | Descripción |
|---|---|
| IAM | Las Lambdas usan un rol existente con permisos acotados (DynamoDB, SNS, SQS, Logs, X-Ray) |
| DynamoDB SSE | Cifrado en reposo habilitado |
| SNS KMS | Topic cifrado con `alias/aws/sns` |
| SQS SSE | Cola cifrada con clave gestionada por SQS |
| SQS policy | Solo el topic SNS puede encolar (condición `aws:SourceArn`) |
| CloudWatch Logs | Retención de 14 días en ambas Lambdas |
| Backend S3 | Cifrado AES-256, versioning, bloqueo de acceso público |
| PITR | Point-In-Time Recovery habilitado en la tabla de usuarios |
| X-Ray tracing | Habilitado en API Gateway y Lambdas |
| Sin credenciales en el repo | `terraform.tfvars` está en `.gitignore`; solo se versiona `.tfvars.example` con placeholders |
