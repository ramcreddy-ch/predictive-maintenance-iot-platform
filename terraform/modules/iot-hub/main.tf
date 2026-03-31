###############################################################################
# IoT Hub Module — AWS IoT Core Rules & Policies
# Author: Ramchandra Chintala
# Description: Ingests MQTT telemetry from factory sensors and securely
#              routes it to MSK for feature engineering.
###############################################################################

# ─── IoT Policy for Factory Devices ─────────────────────────────────────────

resource "aws_iot_policy" "factory_device_policy" {
  name = "${var.project_name}-${var.environment}-factory-devices"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["iot:Connect"]
        Resource = ["arn:aws:iot:${var.aws_region}:${var.account_id}:client/$${iot:Connection.Thing.ThingName}"]
      },
      {
        Effect   = "Allow"
        Action   = ["iot:Publish"]
        Resource = ["arn:aws:iot:${var.aws_region}:${var.account_id}:topic/factory/$${iot:Connection.Thing.ThingName}/telemetry"]
      },
      {
        Effect   = "Allow"
        Action   = ["iot:Subscribe"]
        Resource = ["arn:aws:iot:${var.aws_region}:${var.account_id}:topicfilter/factory/$${iot:Connection.Thing.ThingName}/commands"]
      },
      {
        Effect   = "Allow"
        Action   = ["iot:Receive"]
        Resource = ["arn:aws:iot:${var.aws_region}:${var.account_id}:topic/factory/$${iot:Connection.Thing.ThingName}/commands"]
      }
    ]
  })

  tags = var.tags
}

# ─── IoT Rule to Route Telemetry to Kafka (via Lambda/Kinesis/Direct) ────────
# Note: AWS IoT Core supports routing to Kafka natively via VPC endpoints,
# but using a rule with a Kafka action requires a destination configuration.

resource "aws_iot_vpc_destination" "msk" {
  vpc_destination_configuration {
    subnet_ids         = var.private_subnet_ids
    security_groups    = [var.iot_security_group_id]
    vpc_id             = var.vpc_id
    role_arn           = aws_iam_role.iot_vpc_role.arn
  }
}

resource "aws_iot_topic_rule" "telemetry_to_kafka" {
  name        = replace("${var.project_name}_${var.environment}_route_telemetry", "-", "_")
  description = "Routes factory telemetry to MSK cluster"
  enabled     = true
  sql         = "SELECT * FROM 'factory/+/telemetry'"
  sql_version = "2016-03-23"

  kafka {
    client_properties = {
      "bootstrap.servers" = var.kafka_bootstrap_brokers
      "security.protocol" = "SSL"
    }
    destination_arn = aws_iot_vpc_destination.msk.arn
    topic           = var.kafka_topic_name
  }

  error_action {
    s3 {
      bucket_name = var.dlq_bucket_name
      key         = "iot-dlq/telemetry/$${timestamp()}.json"
      role_arn    = aws_iam_role.iot_error_role.arn
    }
  }

  tags = var.tags
}

# ─── IAM Roles for IoT Core ───────────────────────────────────────────────

resource "aws_iam_role" "iot_vpc_role" {
  name_prefix = "iot-vpc-role-"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "iot.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy" "iot_vpc_policy" {
  name_prefix = "iot-vpc-policy-"
  role        = aws_iam_role.iot_vpc_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ec2:CreateNetworkInterface",
          "ec2:DescribeNetworkInterfaces",
          "ec2:DeleteNetworkInterface",
          "ec2:AssignPrivateIpAddresses",
          "ec2:UnassignPrivateIpAddresses"
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_role" "iot_error_role" {
  name_prefix = "iot-dlq-role-"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "iot.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "iot_dlq_s3" {
  role       = aws_iam_role.iot_error_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonS3FullAccess" # Restrict this down in prod.
}

