# Listing 3.11: AWSLAB10/main.tf
# ==============================================================================
# LAB 10: Pełny ekosystem Serverless – API Gateway, Lambda i NoSQL DynamoDB
# ==============================================================================

terraform {
  required_version = ">= 1.0.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.0"
    }
  }
}

provider "aws" {
  region  = "eu-central-1"
  profile = "terraform"
}



#############################################
# 1. TABELA AMAZON DYNAMODB
#############################################

# Utworzenie bezserwerowej tabeli DynamoDB w trybie PAY_PER_REQUEST
resource "aws_dynamodb_table" "produkty" {
  name         = "ProduktyTF"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }
}

#############################################
# 2. ROLA IAM I POLITYKI DLA AWS LAMBDA
#############################################

# Utworzenie roli wykonawczej dla funkcji Lambda
resource "aws_iam_role" "lambda_role" {
  name = "RolaLambdaServerless-tf"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Service = "lambda.amazonaws.com" }
        Action    = "sts:AssumeRole"
      }
    ]
  })
}

# Podpięcie polityki logowania CloudWatch
resource "aws_iam_role_policy_attachment" "lambda_basic_execution" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# Dedykowana polityka dająca dostęp do operacji na tabeli DynamoDB
resource "aws_iam_policy" "dynamodb_policy" {
  name        = "LambdaDynamoDBPolicy-tf"
  description = "Uprawnienia do zapisu i odczytu z tabeli DynamoDB"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = [
          "dynamodb:Scan",
          "dynamodb:GetItem",
          "dynamodb:PutItem"
        ]
        Resource = aws_dynamodb_table.produkty.arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_dynamodb_attach" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = aws_iam_policy.dynamodb_policy.arn
}

# 3. KOD FUNKCJI LAMBDA (ARCHIWUM ZIP)
#############################################

# Generowanie pliku ZIP z kodem źródłowym w locie
data "archive_file" "lambda_zip" {
  type        = "zip"
  output_path = "${path.module}/lambda_code.zip"

  source {
    content  = <<EOF
import json
import boto3
import os
from decimal import Decimal

# Klasa pomocnicza konwertująca obiekty Decimal z DynamoDB na typy obsługiwane przez JSON
class DecimalEncoder(json.JSONEncoder):
    def default(self, obj):
        if isinstance(obj, Decimal):
            return int(obj) if obj % 1 == 0 else float(obj)
        return super(DecimalEncoder, self).default(obj)

dynamodb = boto3.resource('dynamodb')
table_name = os.environ.get('TABLE_NAME')
table = dynamodb.Table(table_name)

def lambda_handler(event, context):
    # Pobranie metody HTTP bez względu na format zdarzenia API Gateway (v1 lub v2)
    http_method = event.get('httpMethod') or event.get('requestContext', {}).get('http', {}).get('method')
    
    # Pobranie elementów z tabeli i serializacja wyników (GET)
    if http_method == 'GET':
        response = table.scan()
        return {
            'statusCode': 200,
            'headers': {'Content-Type': 'application/json; charset=utf-8'},
            'body': json.dumps(response.get('Items', []), cls=DecimalEncoder, ensure_ascii=False)
        }
    
    # Dodanie elementu do tabeli DynamoDB (POST)
    elif http_method == 'POST':
        body = json.loads(event.get('body', '{}'))
        table.put_item(Item=body)
        return {
            'statusCode': 201,
            'headers': {'Content-Type': 'application/json; charset=utf-8'},
            'body': json.dumps({'message': 'Produkt dodany pomyslnie za pomoca Terraform!'}, ensure_ascii=False)
        }
    
    return {
        'statusCode': 400,
        'headers': {'Content-Type': 'application/json; charset=utf-8'},
        'body': json.dumps({'message': 'Blad: Nieobslugiwana metoda HTTP'}, ensure_ascii=False)
    }
EOF
    filename = "index.py"
  }
}

#############################################
# 4. FUNKCJA AWS LAMBDA
#############################################

resource "aws_lambda_function" "api_lambda" {
  filename         = data.archive_file.lambda_zip.output_path
  function_name    = "ObslugaProduktowTF"
  role             = aws_iam_role.lambda_role.arn
  handler          = "index.lambda_handler"
  runtime          = "python3.12"
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256

  environment {
    variables = {
      TABLE_NAME = aws_dynamodb_table.produkty.name
    }
  }
}

#############################################
# 5. AMAZON API GATEWAY (HTTP API)
#############################################

resource "aws_apigatewayv2_api" "http_api" {
  name          = "ProduktyAPI-TF"
  protocol_type = "HTTP"
}

resource "aws_apigatewayv2_stage" "default_stage" {
  api_id      = aws_apigatewayv2_api.http_api.id
  name        = "$default"
  auto_deploy = true
}

resource "aws_apigatewayv2_integration" "lambda_integration" {
  api_id           = aws_apigatewayv2_api.http_api.id
  integration_type = "AWS_PROXY"
  integration_uri  = aws_lambda_function.api_lambda.invoke_arn
}

# Trasy HTTP (GET i POST)
resource "aws_apigatewayv2_route" "get_route" {
  api_id    = aws_apigatewayv2_api.http_api.id
  route_key = "GET /produkty"
  target    = "integrations/${aws_apigatewayv2_integration.lambda_integration.id}"
}

resource "aws_apigatewayv2_route" "post_route" {
  api_id    = aws_apigatewayv2_api.http_api.id
  route_key = "POST /produkty"
  target    = "integrations/${aws_apigatewayv2_integration.lambda_integration.id}"
}

# Uprawnienie dla API Gateway do wywoływania funkcji Lambda
resource "aws_lambda_permission" "api_gateway_permission" {
  statement_id  = "AllowExecutionFromAPIGateway"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.api_lambda.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.http_api.execution_arn}/*/*"
}

#############################################
# 6. WARTOŚCI WYJŚCIOWE (OUTPUTS)
#############################################

output "api_endpoint" {
  value       = "${aws_apigatewayv2_api.http_api.api_endpoint}/produkty"
  description = "Publiczny adres URL punktu końcowego API"
}