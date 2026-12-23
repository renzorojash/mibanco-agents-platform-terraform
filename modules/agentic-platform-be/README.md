# Módulo `agentic-platform-be`

Infraestructura privada para el backend Java Spring Boot (`mibanco-agents-platform-be`) siguiendo la arquitectura:

```text
Internet -> CloudFront (exclusivo) -> CloudFront VPC Origin -> Internal ALB -> ECS Fargate (subredes privadas)
```

## Recursos que crea

- **ECR privado** (`aws_ecr_repository`) cifrado con KMS, `scan_on_push = true` y política de ciclo de vida.
- **Internal ALB** (`internal = true`) con Target Group `ip` en el puerto `8080` y health check `/actuator/health`.
- **ECS Cluster + Task Definition + Service (Fargate)** en subredes privadas sin IP pública, logs en CloudWatch cifrados con KMS, roles IAM bajo `/carga/` con `permissions_boundary` y circuit breaker habilitado.
- **CloudFront VPC Origin + Distribución CloudFront dedicada** con `Managed-CachingDisabled` y `Managed-AllViewerExceptHostHeader`.
- **Rol OIDC para GitHub Actions** bajo `/carga/` para construir/subir imágenes a ECR y actualizar el servicio ECS.
- **DynamoDB (`aws_dynamodb_table`)** (`<project_name>-metrics-<ambiente>`) con llaves genéricas `PK`/`SK`, `PAY_PER_REQUEST`, cifrado CMK KMS, PITR y permisos CRUD de mínimo privilegio en el Task Role de ECS.
