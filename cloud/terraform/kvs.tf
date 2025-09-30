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

# MediaLive Input from KVS
resource "aws_medialive_input" "kvs_input" {
  name = "kvs-aircraft-input"
  type = "AWS_CDI"
  
  sources {
    url = "kvs://${aws_kinesisvideo_stream.aircraft_stream.name}"
  }
}

# MediaLive Channel - KVS to IVS pipeline
resource "aws_medialive_channel" "kvs_to_ivs" {
  name          = "kvs-to-ivs-channel"
  channel_class = "SINGLE_PIPELINE"
  role_arn      = aws_iam_role.medialive_role.arn

  input_attachments {
    input_attachment_name = "kvs-input"
    input_id             = aws_medialive_input.kvs_input.id
  }

  destinations {
    id = "ivs_destination"
    settings {
      url = aws_ivs_channel.aircraft_live.ingest_endpoint
    }
  }

  destinations {
    id = "archive_destination"
    settings {
      url = "s3://${aws_s3_bucket.data_lake.bucket}/klv-streams/"
    }
  }

  encoder_settings {
    video_descriptions {
      name = "video_klv"
      codec_settings {
        h264_settings {
          bitrate = 2000000
          rate_control_mode = "CBR"
        }
      }
    }

    output_groups {
      name = "ivs_group"
      output_group_settings {
        rtmp_group_settings {
          restart_delay = 15
        }
      }

      outputs {
        output_name = "ivs_output"
        video_description_name = "video_klv"
        output_settings {
          rtmp_output_settings {
            destination {
              destination_ref_id = "ivs_destination"
            }
          }
        }
      }
    }

    output_groups {
      name = "archive_group"
      output_group_settings {
        archive_group_settings {
          destination {
            destination_ref_id = "archive_destination"
          }
        }
      }

      outputs {
        output_name = "archive_output"
        video_description_name = "video_klv"
      }
    }
  }
}

# IAM Role for Lambda
resource "aws_iam_role" "lambda_role" {
  name = "kvs-lambda-role"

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

resource "aws_iam_role_policy" "lambda_policy" {
  name = "kvs-lambda-policy"
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:*:*"
      },
      {
        Effect = "Allow"
        Action = [
          "kinesisvideo:GetDataEndpoint",
          "kinesisvideo:GetMedia",
          "kinesisvideo:ListFragments"
        ]
        Resource = aws_kinesisvideo_stream.aircraft_stream.arn
      },
      {
        Effect = "Allow"
        Action = [
          "rekognition:DetectLabels",
          "rekognition:DetectText"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject"
        ]
        Resource = "${aws_s3_bucket.data_lake.arn}/*"
      }
    ]
  })
}

# IAM Role for MediaLive
resource "aws_iam_role" "medialive_role" {
  name = "medialive-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "medialive.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "medialive_policy" {
  name = "medialive-policy"
  role = aws_iam_role.medialive_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:ListBucket"
        ]
        Resource = [
          aws_s3_bucket.data_lake.arn,
          "${aws_s3_bucket.data_lake.arn}/*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "kinesisvideo:GetDataEndpoint",
          "kinesisvideo:GetMedia",
          "kinesisvideo:ListFragments"
        ]
        Resource = aws_kinesisvideo_stream.aircraft_stream.arn
      },
      {
        Effect = "Allow"
        Action = [
          "ivs:PutMetadata",
          "ivs:StopStream"
        ]
        Resource = aws_ivs_channel.aircraft_live.arn
      }
    ]
  })
}

# Outputs
output "kvs_stream_name" {
  value = aws_kinesisvideo_stream.aircraft_stream.name
}

output "ivs_channel_arn" {
  value = aws_ivs_channel.aircraft_live.arn
}

output "ivs_ingest_endpoint" {
  value = aws_ivs_channel.aircraft_live.ingest_endpoint
}

output "medialive_channel_id" {
  value = aws_medialive_channel.kvs_to_ivs.id
}

output "ivs_playback_url" {
  value = aws_ivs_channel.aircraft_live.playback_url
}