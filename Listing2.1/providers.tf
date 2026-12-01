terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0" # lub najnowsza stabilna wersja
    }
  }
}

# Definicja połączenia z AWS z wykorzystaniem przygotowanego profilu
provider "aws" {
  region  = "eu-central-1"
  profile = "terraform" # Ta nazwa musi być identyczna z nazwą w komendzie 'aws configure --profile'
}