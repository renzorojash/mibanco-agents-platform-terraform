# bootstrap/aws-state

Crea el bucket S3 del estado de Terraform (`mibanco-plataforma-ia-tfstate-prod` por defecto) y su CMK de KMS.
Bloqueo nativo de S3 (`use_lockfile = true`), sin DynamoDB.

Seguridad: versionado `Enabled`, cifrado `aws:kms` con CMK propia (rotación anual), cuatro bloqueos de acceso público,
`BucketOwnerEnforced`, política que deniega `aws:SecureTransport = false` y expiración de versiones no vigentes.

## Uso

```bash
cd bootstrap/aws-state
terraform init
terraform apply -var-file=example.tfvars   # copiar y completar los marcadores
```

Salidas: `bucket_name`, `bucket_arn`, `kms_key_arn` (las dos últimas alimentan `bootstrap/aws-oidc`).

## Migrar el estado local al propio bucket

Tras el primer `apply`, añadir `terraform { backend "s3" {} }` en un archivo `backend.tf` local y ejecutar:

```bash
terraform init -migrate-state \
  -backend-config="bucket=mibanco-plataforma-ia-tfstate-prod" \
  -backend-config="key=bootstrap/aws-state/terraform.tfstate" \
  -backend-config="region=<región D2>" \
  -backend-config="encrypt=true" \
  -backend-config="use_lockfile=true"
```

Después, borrar `terraform.tfstate*` locales. El mismo procedimiento sirve para `aws-oidc`, `azure-oidc` y `org-delegation` (cambiar la `key`).

## Fuera de Terraform

- Acceso entre cuentas al bucket: este bootstrap asume que los roles OIDC viven en la misma cuenta que el bucket. Otras cuentas se alcanzan encadenando roles (ver `aws-oidc`).
- Registro de acceso del bucket: se centraliza en la cuenta de seguridad (excepción `checkov` inline).
