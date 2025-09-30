terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-west-2"
}

# S3 Data Lake
resource "aws_s3_bucket" "data_lake" {
  bucket = "edge-lake-bronze-${random_string.suffix.result}"
}

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# Kinesis Data Stream for telemetry
resource "aws_kinesis_stream" "telemetry_stream" {
  name             = "rover-telemetry-stream"
  shard_count      = 1
  retention_period = 24
}

# Kinesis Firehose for data lake delivery
resource "aws_kinesis_firehose_delivery_stream" "data_lake_delivery" {
  name        = "telemetry-to-datalake"
  destination = "s3"

  kinesis_source_configuration {
    kinesis_stream_arn = aws_kinesis_stream.telemetry_stream.arn
    role_arn          = aws_iam_role.firehose_role.arn
  }

  s3_configuration {
    role_arn   = aws_iam_role.firehose_role.arn
    bucket_arn = aws_s3_bucket.data_lake.arn
    prefix     = "telemetry/year=!{timestamp:yyyy}/month=!{timestamp:MM}/day=!{timestamp:dd}/"
  }
}

# Kinesis Video Stream for aircraft footage
resource "aws_kinesisvideo_stream" "aircraft_stream" {
  name                    = "aircraft-detection-stream"
  data_retention_in_hours = 24
}

# Lambda function for KVS processing
resource "aws_lambda_function" "kvs_processor" {
  filename         = "../lambda/kvs_processor.zip"
  function_name    = "kvs-aircraft-processor"
  role            = aws_iam_role.lambda_role.arn
  handler         = "kvs_processor.lambda_handler"
  runtime         = "python3.9"
  timeout         = 60

  environment {
    variables = {
      KVS_STREAM_NAME = aws_kinesisvideo_stream.aircraft_stream.name
      S3_BUCKET       = aws_s3_bucket.data_lake.bucket
    }
  }
}

# EventBridge rule for KVS processing
resource "aws_cloudwatch_event_rule" "kvs_trigger" {
  name        = "kvs-processing-trigger"
  description = "Trigger KVS processing on new fragments"

  event_pattern = jsonencode({
    source      = ["aws.kinesisvideo"]
    detail-type = ["Kinesis Video Stream Fragment"]
    detail = {
      streamName = [aws_kinesisvideo_stream.aircraft_stream.name]
    }
  })
}

resource "aws_cloudwatch_event_target" "lambda_target" {
  rule      = aws_cloudwatch_event_rule.kvs_trigger.name
  target_id = "KVSProcessorTarget"
  arn       = aws_lambda_function.kvs_processor.arn
}

resource "aws_lambda_permission" "allow_eventbridge" {
  statement_id  = "AllowExecutionFromEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.kvs_processor.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.kvs_trigger.arn
}

# IVS Channel for live streaming
resource "aws_ivs_channel" "aircraft_live" {
  name = "aircraft-live-stream"
  type = "STANDARD"
}

# MediaLive Input for KLV processing
resource "aws_medialive_input" "klv_input" {
  name = "aircraft-klv-input"
  type = "RTMP_PUSH"

  destinations {
    stream_name = "aircraft-stream-1"
  }
  destinations {
    stream_name = "aircraft-stream-2"
  }
}

# MediaLive Channel for KLV metadata processing
resource "aws_medialive_channel" "klv_channel" {
  name          = "aircraft-klv-channel"
  channel_class = "SINGLE_PIPELINE"
  role_arn      = aws_iam_role.medialive_role.arn

  input_attachments {
    input_attachment_name = "aircraft-input"
    input_id             = aws_medialive_input.klv_input.id
  }

  destinations {
    id = "destination1"
    settings {
      url = "s3://${aws_s3_bucket.data_lake.bucket}/live-streams/"
    }
  }

  encoder_settings {
    audio_descriptions {
      audio_selector_name = "default"
      name               = "audio_1"
    }

    video_descriptions {
      name = "video_1"
    }

    output_groups {
      name = "archive_group"
      output_group_settings {
        archive_group_settings {
          destination {
            destination_ref_id = "destination1"
          }
        }
      }

      outputs {
        output_name = "archive_output"
        video_description_name = "video_1"
        audio_description_names = ["audio_1"]
      }
    }
  }
}

# IAM Role for Firehose
resource "aws_iam_role" "firehose_role" {
  name = "firehose-delivery-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "firehose.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "firehose_policy" {
  name = "firehose-delivery-policy"
  role = aws_iam_role.firehose_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:AbortMultipartUpload",
          "s3:GetBucketLocation",
          "s3:GetObject",
          "s3:ListBucket",
          "s3:ListBucketMultipartUploads",
          "s3:PutObject"
        ]
        Resource = [
          aws_s3_bucket.data_lake.arn,
          "${aws_s3_bucket.data_lake.arn}/*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "kinesis:DescribeStream",
          "kinesis:GetShardIterator",
          "kinesis:GetRecords"
        ]
        Resource = aws_kinesis_stream.telemetry_stream.arn
      }
    ]
  })
}