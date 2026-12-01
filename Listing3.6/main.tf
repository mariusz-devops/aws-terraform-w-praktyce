# Listing 3.6: AWSLAB05/main.tf
# ==============================================================================
# LAB 05: Relacyjne bazy danych – Amazon RDS (PostgreSQL)
# ==============================================================================
# 1. DANE POMOCNICZE (AMI dla Amazon Linux 2023)
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

# ==============================================================================
# 2. PRYWATNA SIEĆ VPC I PODSIECI
# ==============================================================================

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "md-vpc-tf"
  }
}

resource "aws_subnet" "private_a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "eu-central-1a"

  tags = {
    Name = "md-subnet-private-a"
  }
}

resource "aws_subnet" "private_b" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "eu-central-1b"

  tags = {
    Name = "md-subnet-private-b"
  }
}

# ==============================================================================
# 3. EC2 INSTANCE CONNECT ENDPOINT
# ==============================================================================

resource "aws_ec2_instance_connect_endpoint" "eic" {
  subnet_id          = aws_subnet.private_a.id
  security_group_ids = [aws_security_group.db_sg.id]

  tags = {
    Name = "md-eic-endpoint-tf"
  }
}

# ==============================================================================
# 4. DB SUBNET GROUP I SECURITY GROUP
# ==============================================================================

resource "aws_db_subnet_group" "main" {
  name       = "md-db-subnet-group-tf"
  subnet_ids = [aws_subnet.private_a.id, aws_subnet.private_b.id]

  tags = {
    Name = "md-db-subnet-group-tf"
  }
}

resource "aws_security_group" "db_sg" {
  name        = "md-db-sg-tf"
  description = "Zezwalaj na ruch z wewnatrz VPC"
  vpc_id      = aws_vpc.main.id

  # Port PostgreSQL dla Bazy RDS
  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.main.cidr_block]
  }

  # Port SSH dla EC2 Instance Connect Endpoint
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.main.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "md-db-sg-tf"
  }
}

# ==============================================================================
# 5. BAZA DANYCH AMAZON RDS POSTGRESQL
# ==============================================================================

resource "aws_db_instance" "default" {
  allocated_storage      = 20
  max_allocated_storage  = 100
  db_name                = "mddatabase"
  engine                 = "postgres"
  engine_version         = "15"
  instance_class         = "db.t3.micro"
  
  username               = "postgres"
  password               = "TwojeTajneHaslo123!"

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.db_sg.id]
  publicly_accessible    = false
  skip_final_snapshot    = true

  multi_az               = false
  backup_retention_period = 1
  backup_window           = "03:00-04:00"

  tags = {
    Name = "md-postgres-db-tf"
  }
}

# ==============================================================================
# 6. TESTOWA INSTANCJA EC2 (Prywatna)
# ==============================================================================

resource "aws_instance" "test_app" {
  ami                   = data.aws_ami.amazon_linux_2023.id
  instance_type         = "t3.micro"
  subnet_id             = aws_subnet.private_a.id
  vpc_security_group_ids = [aws_security_group.db_sg.id]

  tags = {
    Name = "Maszyna do testowania RDS (TF)"
  }
}

# ==============================================================================
# 7. OUTPUTS
# ==============================================================================

output "rds_endpoint" {
  value       = aws_db_instance.default.endpoint
  description = "Endpoint bazy danych RDS"
}

output "ec2_instance_id" {
  value       = aws_instance.test_app.id
  description = "ID instancji testowej EC2"
}