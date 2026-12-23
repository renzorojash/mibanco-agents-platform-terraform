# Stack `agentic-platform-be`

Backend Java 21 + Spring Boot (`mibanco-agents-platform-be`) expuesto exclusivamente mediante **CloudFront → CloudFront VPC Origin → Internal ALB → ECS Fargate** en subredes privadas, con **ECR privado cifrado con KMS**, **CloudWatch Logs cifrado**, soporte opcional para dominio personalizado (**Route 53 + ACM en `us-east-1`**), **WAFv2** y **rol OIDC de despliegue para GitHub Actions** bajo `/carga/`.
