# Red autocontenida para el backend (VPC propia, 2 subredes privadas para ECS/ALB, 1 subred pública + NAT Gateway e IGW para CloudFront VPC Origin).
# Incluye Gateway Endpoints gratuitos hacia S3 (capas ECR) y DynamoDB (acceso de red a cualquier tabla DynamoDB de la región).

locals {
  vpc_cidr           = "10.80.0.0/22"
  be_private_cidrs   = ["10.80.0.0/26", "10.80.0.64/26"]
  be_public_nat_cidr = "10.80.1.0/28"
}

resource "aws_vpc" "backend" {
  cidr_block           = local.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "vpc-agentic-platform-be-${local.account.environment}"
  }
}

# Requisito de AWS CloudFront VPC Origin y salida del NAT Gateway.
resource "aws_internet_gateway" "backend" {
  vpc_id = aws_vpc.backend.id

  tags = {
    Name = "igw-agentic-platform-be-${local.account.environment}"
  }
}

# Subredes privadas dedicadas para las tareas ECS Fargate y el Internal ALB del backend (sin IP pública).
resource "aws_subnet" "be_app" {
  count = length(local.be_private_cidrs)

  vpc_id                  = aws_vpc.backend.id
  cidr_block              = local.be_private_cidrs[count.index]
  availability_zone       = local.account.availability_zones[count.index]
  map_public_ip_on_launch = false

  tags = {
    Name   = "sn-be-app-${count.index + 1}"
    subred = "sn-be-app"
  }
}

# Subred pública mínima para alojar el NAT Gateway.
resource "aws_subnet" "be_public" {
  vpc_id                  = aws_vpc.backend.id
  cidr_block              = local.be_public_nat_cidr
  availability_zone       = local.account.availability_zones[0]
  map_public_ip_on_launch = false

  tags = {
    Name   = "sn-be-public-nat-1"
    subred = "sn-be-public"
  }
}

resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "eip-be-nat-${local.account.environment}"
  }

  depends_on = [aws_internet_gateway.backend]
}

resource "aws_nat_gateway" "backend" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.be_public.id

  tags = {
    Name = "nat-be-${local.account.environment}"
  }

  depends_on = [aws_internet_gateway.backend]
}

resource "aws_route_table" "be_public" {
  vpc_id = aws_vpc.backend.id

  tags = {
    Name = "rt-sn-be-public-1"
  }
}

resource "aws_route" "be_public_igw" {
  route_table_id         = aws_route_table.be_public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.backend.id
}

resource "aws_route_table_association" "be_public" {
  subnet_id      = aws_subnet.be_public.id
  route_table_id = aws_route_table.be_public.id
}

# Tablas de rutas dedicadas por AZ para las subredes privadas del backend.
resource "aws_route_table" "be_app" {
  count  = length(local.be_private_cidrs)
  vpc_id = aws_vpc.backend.id

  tags = {
    Name = "rt-sn-be-app-${count.index + 1}"
  }
}

resource "aws_route" "be_app_nat" {
  count = length(local.be_private_cidrs)

  route_table_id         = aws_route_table.be_app[count.index].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.backend.id
}

resource "aws_route_table_association" "be_app" {
  count = length(local.be_private_cidrs)

  subnet_id      = aws_subnet.be_app[count.index].id
  route_table_id = aws_route_table.be_app[count.index].id
}

# Gateway Endpoint gratuito para S3 (capas de imágenes ECR) asociado a las subredes del backend.
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.backend.id
  service_name      = "com.amazonaws.${local.account.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = aws_route_table.be_app[*].id

  tags = {
    Name = "vpce-be-app-s3"
  }
}

# Gateway Endpoint gratuito para DynamoDB asociado a las subredes del backend.
resource "aws_vpc_endpoint" "dynamodb" {
  vpc_id            = aws_vpc.backend.id
  service_name      = "com.amazonaws.${local.account.region}.dynamodb"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = aws_route_table.be_app[*].id

  tags = {
    Name = "vpce-be-app-dynamodb"
  }
}
