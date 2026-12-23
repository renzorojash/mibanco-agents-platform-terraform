# Fase `frontend` (single-account)

Despliegue del frontend estático `ia-platform-portal-fe` (S3 privado + CloudFront + rol OIDC bajo `/carga/`) en la cuenta independiente `366806316558`.

- **Estado remoto:** `s3://ia-platform-portal-tfstate-dev-366806316558/single-account/frontend/terraform.tfstate` (inicializar siempre con `-backend-config=backend.s3.tfbackend`).
- **Sin colisión:** usa el prefijo `ia-platform-portal-fe-*`, independiente de recursos previos creados fuera de este repositorio.
