# Listing 3.10: AWSLAB09/main.tf
# ==============================================================================
# LAB 09: Konteneryzacja w chmurze – Amazon ECS Fargate i ECR
# ==============================================================================

#############################################
# 1. DOMYŚLNA SIEĆ VPC
#############################################

# Pobranie danych o domyślnej sieci VPC w regionie
data "aws_vpc" "domyslna" {
  default = true
}

# Pobranie listy domyślnych podsieci w ramach wybranej VPC
data "aws_subnets" "domyslne" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.domyslna.id]
  }
}

#############################################
# 2. REPOZYTORIUM ECR
#############################################

# Utworzenie prywatnego rejestru obrazów Docker w Amazon ECR
resource "aws_ecr_repository" "repo" {
  name                 = "moj-repozytorium-app"
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }
}

#############################################
# 3. KLASTER ECS
#############################################

# Utworzenie logicznego klastra ECS dla kontenerów Fargate
resource "aws_ecs_cluster" "klaster" {
  name = "MojECS-Klaster"
}

#############################################
# 4. GRUPA BEZPIECZEŃSTWA (SECURITY GROUP)
#############################################

# Grupa bezpieczeństwa zezwalająca na ruch przychodzący HTTP (port 80)
resource "aws_security_group" "ecs_sg" {
  name        = "ecs-fargate-sg"
  description = "Zezwalaj na ruch HTTP do kontenera ECS Fargate"
  vpc_id      = data.aws_vpc.domyslna.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

#############################################
# 5. ROLA IAM (ECS EXECUTION ROLE)
#############################################

# Rola IAM pozwalająca agentowi ECS na pobieranie obrazów z ECR i wysyłanie logów
resource "aws_iam_role" "ecs_execution_role" {
  name = "ecsTaskExecutionRole-tf"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Service = "ecs-tasks.amazonaws.com" }
        Action    = "sts:AssumeRole"
      }
    ]
  })
}

# Podpięcie oficjalnej polityki AWS do roli wykonawczej ECS
resource "aws_iam_role_policy_attachment" "ecs_execution_role_policy" {
  role       = aws_iam_role.ecs_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

#############################################
# 6. DEFINICJA ZADANIA (TASK DEFINITION)
#############################################

# Szablon określający wymagania sprzętowe i konfigurację kontenera Nginx
resource "aws_ecs_task_definition" "zadanie" {
  family                   = "MojaDefinicjaZadania"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256
  memory                   = 512
  execution_role_arn       = aws_iam_role.ecs_execution_role.arn

  container_definitions = jsonencode([
    {
      name      = "MojKontener"
      image     = "public.ecr.aws/nginx/nginx:latest"
      essential = true
      portMappings = [
        {
          containerPort = 80
          hostPort      = 80
          protocol      = "tcp"
        }
      ]
    }
  ])
}

#############################################
# 7. USŁUGA ECS (ECS SERVICE)
#############################################

# Usługa dbająca o ciągłą pracę żądanej liczby zadań i połączenie z siecią
resource "aws_ecs_service" "usluga" {
  name            = "MojaUslugaECS"
  cluster         = aws_ecs_cluster.klaster.id
  task_definition = aws_ecs_task_definition.zadanie.arn
  desired_count   = 1
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = data.aws_subnets.domyslne.ids
    security_groups  = [aws_security_group.ecs_sg.id]
    assign_public_ip = true
  }

  depends_on = [
    aws_iam_role_policy_attachment.ecs_execution_role_policy
  ]
}

#############################################
# 8. WARTOŚCI WYJŚCIOWE (OUTPUTS)
#############################################

output "ecr_repository_url" {
  value       = aws_ecr_repository.repo.repository_url
  description = "URL do stworzonego repozytorium ECR"
}
