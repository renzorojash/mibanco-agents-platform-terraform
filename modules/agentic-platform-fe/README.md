# Módulo `agentic-platform-fe`

Infraestructura estática para el frontend de la plataforma agéntica (**S3 privado con Origin Access Control + CloudFront HTTP/2 y HTTP/3**), con soporte opcional para dominio personalizado (**Route 53 + ACM en `us-east-1`**), **WAFv2** y **rol de despliegue vía OIDC de GitHub Actions** bajo `/carga/` con `permissions_boundary`.

## Requisitos de uso

- El stack invocador debe proveer los providers `aws` y `aws.us_east_1` (ACM para CloudFront requiere `us-east-1`).
- Cuando se habilite `github_repository` o `github_oidc_subject`, el rol se crea en `/carga/` con `StringEquals` estricto sobre `token.actions.githubusercontent.com:sub`.
