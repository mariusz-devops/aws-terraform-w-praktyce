# Listing 3.3: AWSLAB03/main.tf
# ==============================================================================
# LAB 03: Scalable Load-Balanced Architecture (ALB + ASG)
# ==============================================================================

# ------------------------------------------------------------------------------
# 1. Sieć VPC, Podsieci oraz Internet Gateway
# ------------------------------------------------------------------------------

resource "aws_vpc" "projectalb" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "projectALB-vpc"
  }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.projectalb.id

  tags = {
    Name = "projectALB-igw"
  }
}

# Podsieć publiczna w Strefie Dostępności A
resource "aws_subnet" "public_a" {
  vpc_id                  = aws_vpc.projectalb.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "eu-central-1a"
  map_public_ip_on_launch = true

  tags = {
    Name = "public-eu-central-1a"
  }
}

# Podsieć publiczna w Strefie Dostępności B
resource "aws_subnet" "public_b" {
  vpc_id                  = aws_vpc.projectalb.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = "eu-central-1b"
  map_public_ip_on_launch = true

  tags = {
    Name = "public-eu-central-1b"
  }
}

# Tabela Trasowania dla ruchu internetowego
resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.projectalb.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name = "public-rt"
  }
}

resource "aws_route_table_association" "a" {
  subnet_id      = aws_subnet.public_a.id
  route_table_id = aws_route_table.public_rt.id
}

resource "aws_route_table_association" "b" {
  subnet_id      = aws_subnet.public_b.id
  route_table_id = aws_route_table.public_rt.id
}

# ------------------------------------------------------------------------------
# 2. Grupy Bezpieczeństwa (Security Groups)
# ------------------------------------------------------------------------------

# Security Group dla Load Balancera (otwarta na świat na port 80)
resource "aws_security_group" "alb_sg" {
  name        = "ALB1-SG"
  description = "Ruch wejsciowy HTTP do Load Balancera"
  vpc_id      = aws_vpc.projectalb.id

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

  tags = {
    Name = "ALB1-SG"
  }
}

# Security Group dla instancji EC2 (akceptuje ruch TYLKO z Load Balancera)
resource "aws_security_group" "ec2_sg" {
  name        = "EC2-SG"
  description = "Ruch wejsciowy HTTP wylacznie z Load Balancera"
  vpc_id      = aws_vpc.projectalb.id

  ingress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.alb_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "EC2-SG"
  }
}

# ------------------------------------------------------------------------------
# 3. Wyszukiwanie obrazu AMI i Konfiguracja ALB + Target Group
# ------------------------------------------------------------------------------

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }
}

# Target Group (Grupa docelowa dla ALB)
resource "aws_lb_target_group" "tg1" {
  name     = "TG1"
  port     = 80
  protocol = "HTTP"
  vpc_id   = aws_vpc.projectalb.id

  health_check {
    path                = "/"
    protocol            = "HTTP"
    matcher             = "200"
    interval            = 30
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = {
    Name = "TG1"
  }
}

# Application Load Balancer
resource "aws_lb" "alb1" {
  name               = "ALB1"
  load_balancer_type = "application"
  internal           = false

  security_groups = [aws_security_group.alb_sg.id]
  subnets         = [aws_subnet.public_a.id, aws_subnet.public_b.id]

  tags = {
    Name = "ALB1"
  }
}

# Listener przekazujący ruch z portu 80 do Target Group
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.alb1.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.tg1.arn
  }
}

# ------------------------------------------------------------------------------
# 4. Launch Template & Auto Scaling Group
# ------------------------------------------------------------------------------

resource "aws_launch_template" "demo1" {
  name        = "Demo1"
  description = "Szablon serwera WWW z instalacja Apache"

  image_id      = data.aws_ami.amazon_linux.id
  instance_type = "t3.micro"

  vpc_security_group_ids = [aws_security_group.ec2_sg.id]

  # Skrypt User Data instalujący i uruchamiający serwer Apache
  user_data = base64encode(<<-EOF
              #!/bin/bash
              yum install -y httpd
              systemctl start httpd
              systemctl enable httpd
              echo "Hello from ASG2 WebServer" > /var/www/html/index.html
              EOF
  )

  tag_specifications {
    resource_type = "instance"

    tags = {
      Name = "WebServer"
      Env  = "prod"
    }
  }
}

resource "aws_autoscaling_group" "asg2" {
  name = "ASG2"

  min_size         = 1
  max_size         = 4
  desired_capacity = 2

  vpc_zone_identifier = [
    aws_subnet.public_a.id,
    aws_subnet.public_b.id
  ]

  health_check_type         = "ELB"
  health_check_grace_period = 120

  launch_template {
    id      = aws_launch_template.demo1.id
    version = "$Latest"
  }
}

# Podpięcie Auto Scaling Group pod Target Group
resource "aws_autoscaling_attachment" "asg2_tg1" {
  autoscaling_group_name = aws_autoscaling_group.asg2.id
  lb_target_group_arn    = aws_lb_target_group.tg1.arn
}

# ------------------------------------------------------------------------------
# 5. Wyjścia (Outputs)
# ------------------------------------------------------------------------------

output "alb_dns_name" {
  description = "Publiczny adres DNS Load Balancera"
  value       = aws_lb.alb1.dns_name
}