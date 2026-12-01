# Listing 3.7: AWSLAB06/main.tf
# ==============================================================================
# LAB 06: Bezpieczeństwo i sekretne dane – AWS Secrets Manager 
# ==============================================================================

# ==============================================================================
# 1. DANE POMOCNICZE I GENERATOR LOSOWEGO HASŁA
# ==============================================================================

data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

# Generowanie bezpiecznego, losowego hasła (brak hardcodingu!)
resource "random_password" "db_password" {
  length           = 16
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

# ==============================================================================
# 2. SIEĆ VPC, PODSIECIE I INTERNET GATEWAY
# ==============================================================================

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "md-vpc-lab06-tf"
  }
}

resource "aws_internet_gateway" "gw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "md-igw-lab06"
  }
}

# Podsieć publiczna dla instancji testowej EC2
resource "aws_subnet" "public_a" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.10.0/24"
  availability_zone       = "eu-central-1a"
  map_public_ip_on_launch = true # Automatyczne przydzielanie publicznego IP

  tags = {
    Name = "md-subnet-public-a"
  }
}

# Podsieci prywatne dla bazy RDS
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

# Routing dla podsieci publicznej
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.gw.id
  }

  tags = {
    Name = "md-public-rt-lab06"
  }
}

resource "aws_route_table_association" "public_a" {
  subnet_id      = aws_subnet.public_a.id
  route_table_id = aws_route_table.public.id
}

# ==============================================================================
# 3. AWS SECRETS MANAGER I SSM PARAMETER STORE
# ==============================================================================

# A. AWS Secrets Manager (Dla hasła do bazy)
resource "aws_secretsmanager_secret" "db_secret" {
  name                    = "md-db-secret-lab06-tf"
  recovery_window_in_days = 0 # Bezpośrednie usunięcie bez okresu kwarantanny dla testów

  tags = {
    Name = "md-db-secret-lab06-tf"
  }
}

resource "aws_secretsmanager_secret_version" "db_secret_val" {
  secret_id = aws_secretsmanager_secret.db_secret.id
  secret_string = jsonencode({
    username = "postgres"
    password = random_password.db_password.result
    engine   = "postgres"
    port     = 5432
  })
}

# B. SSM Parameter Store (Dla niezaufanych parametrów konfiguracyjnych)
resource "aws_ssm_parameter" "db_name" {
  name  = "/config/mddatabase/dbname"
  type  = "String"
  value = "mddatabase"
}

# ==============================================================================
# 4. IAM ROLE ORAZ INSTANCE PROFILE DLA EC2
# ==============================================================================

resource "aws_iam_role" "ec2_role" {
  name = "md-ec2-secrets-role-tf"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
}

# Polityka zezwalająca na odczyt z Secrets Manager oraz SSM
resource "aws_iam_policy" "secrets_read_policy" {
  name        = "md-secrets-read-policy-tf"
  description = "Dostep do pobierania sekretow i parametrow"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = aws_secretsmanager_secret.db_secret.arn
      },
      {
        Effect   = "Allow"
        Action   = ["ssm:GetParameter", "ssm:GetParameters"]
        Resource = aws_ssm_parameter.db_name.arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "attach_secrets" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = aws_iam_policy.secrets_read_policy.arn
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "md-ec2-secrets-profile-tf"
  role = aws_iam_role.ec2_role.name
}

# ==============================================================================
# 5. SECURITY GROUP, BAZA DANYCH RDS I INSTANCJA EC2
# ==============================================================================

resource "aws_db_subnet_group" "main" {
  name       = "md-db-subnet-group-lab06"
  subnet_ids = [aws_subnet.private_a.id, aws_subnet.private_b.id]
}

resource "aws_security_group" "sg" {
  name        = "md-sg-lab06"
  description = "Zezwol na ruch SSH oraz ruch wewnetrzny VPC"
  vpc_id      = aws_vpc.main.id

  # 1. Dostęp SSH na porcie 22 (wymagany dla przeglądarkowego EC2 Instance Connect)
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # 2. Pełny ruch wewnątrz całej sieci VPC (dla połączeń EC2 <-> RDS)
  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.main.cidr_block]
  }

  # 3. Pełny ruch wychodzący na świat (pobieranie pakietów i komunikacja z API AWS)
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "md-sg-lab06"
  }
}

resource "aws_db_instance" "default" {
  allocated_storage     = 20
  max_allocated_storage = 100
  db_name               = aws_ssm_parameter.db_name.value
  engine                = "postgres"
  engine_version        = "15"
  instance_class        = "db.t3.micro"
  
  # Pobranie danych uwierzytelniających z wygenerowanego sekretu
  username              = jsondecode(aws_secretsmanager_secret_version.db_secret_val.secret_string)["username"]
  password              = jsondecode(aws_secretsmanager_secret_version.db_secret_val.secret_string)["password"]

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.sg.id]
  publicly_accessible    = false
  skip_final_snapshot    = true
  
  backup_retention_period = 1
}

resource "aws_instance" "app_node" {
  ami                    = data.aws_ami.amazon_linux_2023.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.public_a.id # Podsieć publiczna z wyjściem na świat
  vpc_security_group_ids = [aws_security_group.sg.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2_profile.name

  tags = {
    Name = "md-app-node-lab06"
  }
}

# ==============================================================================
# 6. OUTPUTS
# ==============================================================================

output "secret_arn" {
  value       = aws_secretsmanager_secret.db_secret.arn
  description = "ARN utworzonego sekretu w AWS Secrets Manager"
}

output "ssm_parameter_name" {
  value       = aws_ssm_parameter.db_name.name
  description = "Nazwa parametru w SSM Parameter Store"
}