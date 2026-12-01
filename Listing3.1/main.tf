# Listing 3.1: AWSLAB01/main.tf
# 1. Tworzenie VPC
resource "aws_vpc" "lab_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "lab-vpc-tf"
  }
}

# 2. Tworzenie Podsieci
resource "aws_subnet" "pub_web" {
  vpc_id                  = aws_vpc.lab_vpc.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "eu-central-1a"
  map_public_ip_on_launch = true

  tags = {
    Name = "pub-subnet-web-tf"
  }
}

resource "aws_subnet" "priv_app" {
  vpc_id            = aws_vpc.lab_vpc.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "eu-central-1a"

  tags = {
    Name = "priv-subnet-app-tf"
  }
}

resource "aws_subnet" "priv_db" {
  vpc_id            = aws_vpc.lab_vpc.id
  cidr_block        = "10.0.3.0/24"
  availability_zone = "eu-central-1a"

  tags = {
    Name = "priv-subnet-db-tf"
  }
}

# 3. Internet Gateway & Route Table
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.lab_vpc.id

  tags = {
    Name = "lab-igw-tf"
  }
}

resource "aws_route_table" "pub_rt" {
  vpc_id = aws_vpc.lab_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name = "pub-rt-tf"
  }
}

resource "aws_route_table_association" "pub_assoc" {
  subnet_id      = aws_subnet.pub_web.id
  route_table_id = aws_route_table.pub_rt.id
}

# 4. Security Groups
resource "aws_security_group" "sg_web" {
  name        = "web-sg-tf" # Uwaga: nazwa nie może rozpoczynać się od "sg-"
  description = "Security Group dla serwerow Web"
  vpc_id      = aws_vpc.lab_vpc.id

  # Niezbędne dla połączenia przez EC2 Instance Connect z konsoli AWS
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = -1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "web-sg-tf"
  }
}

resource "aws_security_group" "sg_app" {
  name        = "app-sg-tf" # Uwaga: nazwa nie może rozpoczynać się od "sg-"
  description = "Security Group dla aplikacji"
  vpc_id      = aws_vpc.lab_vpc.id

  ingress {
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.sg_web.id]
  }

  ingress {
    from_port       = -1
    to_port         = -1
    protocol        = "icmp"
    security_groups = [aws_security_group.sg_web.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "app-sg-tf"
  }
}

resource "aws_security_group" "sg_db" {
  name        = "db-sg-tf" # Uwaga: nazwa nie może rozpoczynać się od "sg-"
  description = "Security Group dla bazy danych"
  vpc_id      = aws_vpc.lab_vpc.id

  ingress {
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.sg_app.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "db-sg-tf"
  }
}

# 5. Pobranie obrazu Amazon Linux 2023 (Kwalifikujący się do Free Tier)
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

# 6. Instancje EC2 (Typ t3.micro objęty opcją Free Tier)
resource "aws_instance" "ec2_web" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.pub_web.id
  vpc_security_group_ids = [aws_security_group.sg_web.id]

  tags = {
    Name = "ec2-web-tf"
  }
}

resource "aws_instance" "ec2_app" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.priv_app.id
  vpc_security_group_ids = [aws_security_group.sg_app.id]

  tags = {
    Name = "ec2-app-tf"
  }
}

resource "aws_instance" "ec2_db" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.priv_db.id
  vpc_security_group_ids = [aws_security_group.sg_db.id]

  tags = {
    Name = "ec2-db-tf"
  }
}