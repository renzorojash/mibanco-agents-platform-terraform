# Fase `frontend` (single-account)

Despliegue del frontend estático `mibanco-agentic-platform-fe` (S3 privado + CloudFront + rol OIDC bajo `/carga/`) en la cuenta independiente `594207707372`.

- **Estado remoto:** `s3://mibanco-ia-tfstate-dev-594207707372/single-account/frontend/terraform.tfstate` (inicializar siempre con `-backend-config=backend.s3.tfbackend`).
- **Sin colisión:** usa el prefijo `mibanco-agentic-platform-fe-*`, independiente de recursos previos creados fuera de este repositorio.
