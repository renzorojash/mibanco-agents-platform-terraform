# mibanco-agents-platform-terraform

Repositorio Terraform independiente y autocontenido para desplegar el **Backend** (ECS Fargate + Internal ALB + CloudFront VPC Origin + ECR + DynamoDB + KMS + VPC propia) y el **Frontend** (S3 + CloudFront OAC) de la plataforma agéntica en una nueva cuenta AWS.

## Estructura

```text
.
├── deployments/single-account/
│   ├── account.json         # Cuenta AWS, región, AZs y parámetros opcionales
│   ├── backend/             # Root autocontenido (VPC + NAT + Gateway Endpoints + BE)
│   └── frontend/            # Root independiente (S3 + CloudFront + log-mirror opcional)
├── modules/
│   ├── agentic-platform-be/
│   └── agentic-platform-fe/
└── stacks/
    ├── agentic-platform-be/
    └── agentic-platform-fe/
```

## Antes de desplegar en una nueva cuenta AWS

1. **Crear el bucket S3 y clave KMS de estado (una sola vez):**
   * Edita `bootstrap/aws-state/single-account.tfvars` con el `bucket_name` deseado (ej. `mibanco-agents-tfstate-dev-<tu-account-id>`).
   * Ejecuta:
     ```bash
     cd bootstrap/aws-state
     terraform init
     terraform apply -var-file=single-account.tfvars
     ```
   * Copia los outputs (`bucket_name` y `kms_key_arn`).
2. **Actualizar `deployments/single-account/account.json`:**
   * `account_id`, `region`, `availability_zones`, `environment`, `owner`, `cost_tag`.
   * *(Opcional)* `permissions_boundary_arn` si la cuenta usa boundary.
   * *(Opcional)* `backend_source_location`, `frontend_source_location`, `codestar_connection_arn` y `backend_api_url` si conectas AWS CodeBuild directamente a tu repositorio fuente.
   * *(Opcional)* `additional_dynamodb_table_arns` (por ejemplo `["arn:aws:dynamodb:us-east-2:<CUENTA>:table/*"]`) para dar acceso al backend a cualquier tabla DynamoDB de la cuenta.
2. **Actualizar `backend.s3.tfbackend`** en `deployments/single-account/backend/` y `deployments/single-account/frontend/` con el bucket S3 y KMS de Terraform state de la nueva cuenta.
3. **Desplegar:**
   ```bash
   # Backend (incluye VPC autocontenida con NAT Gateway y Gateway Endpoints S3/DynamoDB)
   cd deployments/single-account/backend
   terraform init -backend-config=backend.s3.tfbackend
   terraform apply

   # Frontend
   cd ../frontend
   terraform init -backend-config=backend.s3.tfbackend
   terraform apply
   ```
