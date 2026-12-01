# Listing 3.2: AWSLAB02/main.tf
# ==============================================================================
# LAB 2: Auto Scaling Group & Launch Template
# ==============================================================================

# ------------------------------------------------------------------------------
# 1. Pobieranie danych z AWS (Data Sources)
# ------------------------------------------------------------------------------

# Pobranie domyślnego VPC z konta AWS
data "aws_vpc" "default" {
  default = true
}

# Pobranie domyślnej podsieci w strefie eu-central-1c
data "aws_subnet" "eu_central_1c" {
  filter {
    name   = "availability-zone"
    values = ["eu-central-1c"]
  }

  filter {
    name   = "default-for-az"
    values = ["true"]
  }
}

# Pobranie najnowszego obrazu Amazon Linux 2023 (Free Tier)
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }
}

# ------------------------------------------------------------------------------
# 2. Grupa Bezpieczeństwa (Security Group)
# ------------------------------------------------------------------------------

resource "aws_security_group" "websg" {
  name        = "WebSG"
  description = "Grupa bezpieczenstwa zezwalajaca na ruch HTTP oraz SSH"
  vpc_id      = data.aws_vpc.default.id

  # Dostęp HTTP z dowolnego miejsca
  ingress {
    description = "Ruch HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Dostęp SSH z dowolnego miejsca (dla testów / EC2 Instance Connect)
  ingress {
    description = "Ruch SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Pełny ruch wychodzący
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "WebSG"
  }
}

# ------------------------------------------------------------------------------
# 3. Szablon Uruchomienia (Launch Template)
# ------------------------------------------------------------------------------

resource "aws_launch_template" "demo1" {
  name        = "MD-Demo1" # Użyj własnych inicjałów, np. MD-Demo1
  description = "Szablon uruchomieniowy dla serwerow aplikacyjnych app1"

  image_id      = data.aws_ami.amazon_linux_2023.id
  instance_type = "t3.micro" # Domyślny typ objęty AWS Free Tier

  vpc_security_group_ids = [
    aws_security_group.websg.id
  ]

  # Tagi automatycznie przypisywane do każdej nowo utworzonej instancji EC2
  tag_specifications {
    resource_type = "instance"

    tags = {
      Name       = "WebServer"
      Env        = "prod"
      AppName    = "app1"
      Version    = "1.0"
      CostCentre = "11111"
    }
  }

  tags = {
    Name = "MD-Demo1"
  }
}

# ------------------------------------------------------------------------------
# 4. Grupa Auto Scaling (Auto Scaling Group)
# ------------------------------------------------------------------------------

resource "aws_autoscaling_group" "asg1" {
  name = "MD-ASG1" # Użyj własnych inicjałów, np. MD-ASG1

  min_size         = 1
  max_size         = 4
  desired_capacity = 2

  # Wdrożenie w podsieci eu-central-1c
  vpc_zone_identifier = [
    data.aws_subnet.eu_central_1c.id
  ]

  # Podpięcie szablonu uruchomieniowego w najnowszej wersji ($Latest)
  launch_template {
    id      = aws_launch_template.demo1.id
    version = "$Latest"
  }

  health_check_type = "EC2"

  # Tagi przekazywane do instancji podczas ich automatycznego tworzenia
  tag {
    key                 = "Name"
    value               = "WebServer"
    propagate_at_launch = true
  }

  tag {
    key                 = "Env"
    value               = "prod"
    propagate_at_launch = true
  }

  tag {
    key                 = "AppName"
    value               = "app1"
    propagate_at_launch = true
  }

  tag {
    key                 = "Version"
    value               = "1.0"
    propagate_at_launch = true
  }

  tag {
    key                 = "CostCentre"
    value               = "11111"
    propagate_at_launch = true
  }
}

# ------------------------------------------------------------------------------
# 5. Polityka Skalowania (Target Tracking Scaling Policy)
# ------------------------------------------------------------------------------

resource "aws_autoscaling_policy" "cpu50" {
  name                   = "cpu50-policy"
  autoscaling_group_name = aws_autoscaling_group.asg1.name

  policy_type = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }

    # Ustawienie docelowego średniego obciążenia procesora na 50%
    target_value = 50.0
  }
}

# ------------------------------------------------------------------------------
# 6. Wyjścia (Outputs)
# ------------------------------------------------------------------------------

output "launch_template_name" {
  description = "Nazwa utworzonego Szablonu Uruchomienia"
  value       = aws_launch_template.demo1.name
}

output "autoscaling_group_name" {
  description = "Nazwa utworzonej Grupy Auto Scaling"
  value       = aws_autoscaling_group.asg1.name
}

output "amazon_linux_ami_id" {
  description = "ID użytego obrazu AMI Amazon Linux 2023"
  value       = data.aws_ami.amazon_linux_2023.id
}