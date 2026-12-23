# Internal Application Load Balancer y Security Groups para CloudFront VPC Origin -> Internal ALB -> ECS Fargate.

data "aws_vpc" "selected" {
  id = var.vpc_id
}

data "aws_ec2_managed_prefix_list" "cloudfront_origin_facing" {
  name = "com.amazonaws.global.cloudfront.origin-facing"
}

locals {
  short_project = replace(var.project_name, "agentic-platform", "ag")
  alb_name      = trim(substr("alb-${local.short_project}-be-${var.ambiente}", 0, 32), "-")
  tg_name       = trim(substr("tg-${local.short_project}-be-${var.ambiente}", 0, 32), "-")
}

# Security Group del Internal ALB; solo acepta tráfico HTTP proveniente de CloudFront.
resource "aws_security_group" "alb" {
  name        = "${var.project_name}-be-alb-sg-${var.ambiente}"
  description = "Security Group del Internal ALB para ${var.project_name}-be (${var.ambiente})"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${var.project_name}-be-alb-sg-${var.ambiente}"
  }
}

# Regla de entrada HTTP (puerto 80) restringida a la managed prefix list oficial de CloudFront Origin-Facing.
resource "aws_vpc_security_group_ingress_rule" "alb_http_from_cloudfront" {
  #checkov:skip=CKV_AWS_260: Ingreso HTTP restringido a la managed prefix list oficial de CloudFront Origin-Facing en ALB interno.
  security_group_id = aws_security_group.alb.id
  description       = "HTTP desde CloudFront VPC Origin (managed prefix list)"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  prefix_list_id    = data.aws_ec2_managed_prefix_list.cloudfront_origin_facing.id
}

# Regla de salida del ALB hacia las tareas ECS Fargate únicamente en el puerto del contenedor.
resource "aws_vpc_security_group_egress_rule" "alb_to_ecs" {
  security_group_id            = aws_security_group.alb.id
  description                  = "Reenvio HTTP hacia tareas ECS Fargate en el puerto de la aplicacion"
  ip_protocol                  = "tcp"
  from_port                    = var.container_port
  to_port                      = var.container_port
  referenced_security_group_id = aws_security_group.ecs.id
}

# Application Load Balancer interno (sin IP pública) que recibe tráfico desde CloudFront VPC Origin.
resource "aws_lb" "backend" {
  #checkov:skip=CKV_AWS_91: Access logging de ALB se habilitará con el bucket centralizado de observabilidad.
  #checkov:skip=CKV_AWS_150: Protección contra borrado configurable vía var.enable_deletion_protection (activa en prod).
  #checkov:skip=CKV2_AWS_20: TLS termina en CloudFront (redirect-to-https); el ALB interno recibe HTTP vía VPC Origin privado.
  name                       = local.alb_name
  internal                   = true
  load_balancer_type         = "application"
  security_groups            = [aws_security_group.alb.id]
  subnets                    = var.private_subnet_ids
  drop_invalid_header_fields = true
  enable_deletion_protection = var.enable_deletion_protection

  tags = {
    Name = local.alb_name
  }
}

# Target Group de tipo IP para enrutar peticiones hacia las tareas Fargate y verificar su salud (/actuator/health).
resource "aws_lb_target_group" "backend" {
  #checkov:skip=CKV_AWS_378: Tráfico interno en VPC privada desde Internal ALB hacia contenedor Spring Boot en puerto 8080.
  name        = local.tg_name
  port        = var.container_port
  protocol    = "HTTP"
  target_type = "ip"
  vpc_id      = var.vpc_id

  health_check {
    enabled             = true
    path                = var.health_check_path
    port                = "traffic-port"
    protocol            = "HTTP"
    matcher             = "200"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = {
    Name = local.tg_name
  }
}

# Listener HTTP en el puerto 80 del ALB interno; si origin_verify_header_value está definido, rechaza por defecto con 403.
resource "aws_lb_listener" "http" {
  #checkov:skip=CKV_AWS_2: Listener HTTP interno detrás de CloudFront VPC Origin; TLS termina en el borde de CloudFront.
  #checkov:skip=CKV_AWS_103: TLS termina en CloudFront; tráfico interno en VPC privada hacia el ALB.
  load_balancer_arn = aws_lb.backend.arn
  port              = 80
  protocol          = "HTTP"

  dynamic "default_action" {
    for_each = var.origin_verify_header_value == "" ? [1] : []
    content {
      type             = "forward"
      target_group_arn = aws_lb_target_group.backend.arn
    }
  }

  dynamic "default_action" {
    for_each = var.origin_verify_header_value != "" ? [1] : []
    content {
      type = "fixed-response"
      fixed_response {
        content_type = "application/json"
        message_body = "{\"error\":\"Forbidden\"}"
        status_code  = "403"
      }
    }
  }
}

# Regla opcional del listener que reenvía al Target Group solo si coincide la cabecera secreta X-Origin-Verify.
resource "aws_lb_listener_rule" "origin_verify" {
  count        = var.origin_verify_header_value != "" ? 1 : 0
  listener_arn = aws_lb_listener.http.arn
  priority     = 10

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.backend.arn
  }

  condition {
    http_header {
      http_header_name = "X-Origin-Verify"
      values           = [var.origin_verify_header_value]
    }
  }
}
