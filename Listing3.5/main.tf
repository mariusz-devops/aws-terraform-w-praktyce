# Listing 3.5: AWSLAB04/main.tf
# ==============================================================================
# LAB 04: Event-Driven Architecture (Amazon SQS + AWS Lambda)
# ==============================================================================

# ------------------------------------------------------------------------------
# 1. Kolejka Amazon SQS
# ------------------------------------------------------------------------------

resource "aws_sqs_queue" "myqueue1" {
  name                      = "MyQueue1"
  delay_seconds             = 0
  max_message_size          = 262144
  message_retention_seconds = 345600
  receive_wait_time_seconds = 0

  tags = {
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

# ------------------------------------------------------------------------------
# 2. Tożsamość IAM i Uprawnienia dla AWS Lambda
# ------------------------------------------------------------------------------

# Rola IAM pozwalająca usłudze Lambda na przejęcie tożsamości
resource "aws_iam_role" "lambda_role" {
  name = "MyLambdaFunction1-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })
}

# Podstawowe prawa do zapisu logów w Amazon CloudWatch
resource "aws_iam_role_policy_attachment" "basic_execution" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# Uprawnienia do pełnej obsługi kolejki SQS (odczyt, usuwanie przetworzonych wiadomości)
resource "aws_iam_role_policy_attachment" "sqs_access" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSQSFullAccess"
}

# ------------------------------------------------------------------------------
# 3. Pakowanie kodu Python i Wdrożenie Funkcji AWS Lambda
# ------------------------------------------------------------------------------

# Automatyczne pakowanie pliku lambda_function.py do archiwum zip
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_file = "${path.module}/lambda_function.py"
  output_path = "${path.module}/lambda.zip"
}

# Definicja funkcji AWS Lambda
resource "aws_lambda_function" "mylambdafunction1" {
  function_name    = "MyLambdaFunction1"
  filename         = data.archive_file.lambda_zip.output_path
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256
  role             = aws_iam_role.lambda_role.arn
  runtime          = "python3.13"
  handler          = "lambda_function.lambda_handler"

  depends_on = [
    aws_iam_role_policy_attachment.basic_execution,
    aws_iam_role_policy_attachment.sqs_access
  ]
}

# ------------------------------------------------------------------------------
# 4. Czyszczenie osieroconych powiązań (Ghost Mapping Cleaner)
# ------------------------------------------------------------------------------

# Mechanizm zapobiegający błędom nakładania się mapowań przy ponownym wdrożeniu
resource "null_resource" "ghost_mapping_cleaner" {
  triggers = {
    always_run = "${timestamp()}"
  }

  provisioner "local-exec" {
    command     = <<EOT
      UUID=$(aws lambda list-event-source-mappings --function-name MyLambdaFunction1 --region eu-central-1 --query "EventSourceMappings[0].UUID" --output text 2>/dev/null)
      if [ "$UUID" != "None" ] && [ ! -z "$UUID" ]; then
        echo "Wykryto stare powiazanie triggera ($UUID). Czyszczenie przed wdrozeniem..."
        aws lambda delete-event-source-mapping --uuid $UUID --region eu-central-1
        sleep 10
      else
        echo "Brak osieroconych powiazan. Kontynuowanie czystego wdrozenia!"
      fi
    EOT
    on_failure  = continue
  }
}

# ------------------------------------------------------------------------------
# 5. Podłączenie Wyzwalacza SQS Trigger (Event Source Mapping)
# ------------------------------------------------------------------------------

resource "aws_lambda_event_source_mapping" "sqs_trigger" {
  depends_on = [null_resource.ghost_mapping_cleaner]

  event_source_arn = aws_sqs_queue.myqueue1.arn
  function_name    = aws_lambda_function.mylambdafunction1.function_name
  batch_size       = 10
  enabled          = true
}

# ------------------------------------------------------------------------------
# 6. Wyjścia (Outputs)
# ------------------------------------------------------------------------------

output "sqs_queue_url" {
  description = "Adres URL kolejki SQS do wysyłania wiadomości"
  value       = aws_sqs_queue.myqueue1.id
}

output "lambda_function_arn" {
  description = "ARN utworzonej funkcji Lambda"
  value       = aws_lambda_function.mylambdafunction1.arn
}
