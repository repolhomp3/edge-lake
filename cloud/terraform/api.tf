# API Gateway for dashboard backend
resource "aws_api_gateway_rest_api" "edge_lake_api" {
  name        = "edge-lake-api"
  description = "Edge Lake Dashboard API"
}

resource "aws_api_gateway_resource" "stats" {
  rest_api_id = aws_api_gateway_rest_api.edge_lake_api.id
  parent_id   = aws_api_gateway_rest_api.edge_lake_api.root_resource_id
  path_part   = "stats"
}

resource "aws_api_gateway_resource" "detections" {
  rest_api_id = aws_api_gateway_rest_api.edge_lake_api.id
  parent_id   = aws_api_gateway_rest_api.edge_lake_api.root_resource_id
  path_part   = "detections"
}

# GET /stats
resource "aws_api_gateway_method" "get_stats" {
  rest_api_id   = aws_api_gateway_rest_api.edge_lake_api.id
  resource_id   = aws_api_gateway_resource.stats.id
  http_method   = "GET"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "stats_integration" {
  rest_api_id = aws_api_gateway_rest_api.edge_lake_api.id
  resource_id = aws_api_gateway_resource.stats.id
  http_method = aws_api_gateway_method.get_stats.http_method

  integration_http_method = "POST"
  type                   = "AWS_PROXY"
  uri                    = aws_lambda_function.api_handler.invoke_arn
}

# GET /detections
resource "aws_api_gateway_method" "get_detections" {
  rest_api_id   = aws_api_gateway_rest_api.edge_lake_api.id
  resource_id   = aws_api_gateway_resource.detections.id
  http_method   = "GET"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "detections_integration" {
  rest_api_id = aws_api_gateway_rest_api.edge_lake_api.id
  resource_id = aws_api_gateway_resource.detections.id
  http_method = aws_api_gateway_method.get_detections.http_method

  integration_http_method = "POST"
  type                   = "AWS_PROXY"
  uri                    = aws_lambda_function.api_handler.invoke_arn
}

# CORS
resource "aws_api_gateway_method" "options_stats" {
  rest_api_id   = aws_api_gateway_rest_api.edge_lake_api.id
  resource_id   = aws_api_gateway_resource.stats.id
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "options_stats_integration" {
  rest_api_id = aws_api_gateway_rest_api.edge_lake_api.id
  resource_id = aws_api_gateway_resource.stats.id
  http_method = aws_api_gateway_method.options_stats.http_method
  type        = "MOCK"

  request_templates = {
    "application/json" = jsonencode({
      statusCode = 200
    })
  }
}

resource "aws_api_gateway_method_response" "options_stats_response" {
  rest_api_id = aws_api_gateway_rest_api.edge_lake_api.id
  resource_id = aws_api_gateway_resource.stats.id
  http_method = aws_api_gateway_method.options_stats.http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = true
    "method.response.header.Access-Control-Allow-Methods" = true
    "method.response.header.Access-Control-Allow-Origin"  = true
  }
}

resource "aws_api_gateway_integration_response" "options_stats_integration_response" {
  rest_api_id = aws_api_gateway_rest_api.edge_lake_api.id
  resource_id = aws_api_gateway_resource.stats.id
  http_method = aws_api_gateway_method.options_stats.http_method
  status_code = aws_api_gateway_method_response.options_stats_response.status_code

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = "'Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token'"
    "method.response.header.Access-Control-Allow-Methods" = "'GET,OPTIONS'"
    "method.response.header.Access-Control-Allow-Origin"  = "'*'"
  }
}

# API Gateway deployment
resource "aws_api_gateway_deployment" "edge_lake_deployment" {
  depends_on = [
    aws_api_gateway_integration.stats_integration,
    aws_api_gateway_integration.detections_integration,
  ]

  rest_api_id = aws_api_gateway_rest_api.edge_lake_api.id
  stage_name  = "prod"
}

# Lambda function for API
resource "aws_lambda_function" "api_handler" {
  filename         = "../lambda/api_handler.zip"
  function_name    = "edge-lake-api-handler"
  role            = aws_iam_role.api_lambda_role.arn
  handler         = "api_handler.lambda_handler"
  runtime         = "python3.9"
  timeout         = 30

  environment {
    variables = {
      DB_CLUSTER_ARN = aws_rds_cluster.aurora_cluster.arn
      DB_SECRET_ARN  = aws_rds_cluster.aurora_cluster.master_user_secret[0].secret_arn
      S3_BUCKET      = aws_s3_bucket.data_lake.bucket
    }
  }

  vpc_config {
    subnet_ids         = [aws_subnet.private_a.id, aws_subnet.private_b.id]
    security_group_ids = [aws_security_group.lambda_sg.id]
  }
}

# Lambda permissions
resource "aws_lambda_permission" "api_gateway_invoke" {
  statement_id  = "AllowExecutionFromAPIGateway"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.api_handler.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.edge_lake_api.execution_arn}/*/*"
}

# IAM role for API Lambda
resource "aws_iam_role" "api_lambda_role" {
  name = "api-lambda-role"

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

resource "aws_iam_role_policy" "api_lambda_policy" {
  name = "api-lambda-policy"
  role = aws_iam_role.api_lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "ec2:CreateNetworkInterface",
          "ec2:DescribeNetworkInterfaces",
          "ec2:DeleteNetworkInterface"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "rds-data:ExecuteStatement",
          "rds-data:BatchExecuteStatement",
          "rds-data:BeginTransaction",
          "rds-data:CommitTransaction",
          "rds-data:RollbackTransaction"
        ]
        Resource = aws_rds_cluster.aurora_cluster.arn
      },
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = aws_rds_cluster.aurora_cluster.master_user_secret[0].secret_arn
      },
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:ListBucket"
        ]
        Resource = [
          aws_s3_bucket.data_lake.arn,
          "${aws_s3_bucket.data_lake.arn}/*"
        ]
      }
    ]
  })
}

# Security group for Lambda
resource "aws_security_group" "lambda_sg" {
  name_prefix = "lambda-sg"
  vpc_id      = aws_vpc.main.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Outputs
output "api_gateway_url" {
  value = "${aws_api_gateway_deployment.edge_lake_deployment.invoke_url}"
}

output "aurora_endpoint" {
  value = aws_rds_cluster.aurora_cluster.endpoint
}