# Cost saving for dev: a Python Lambda scales the EKS node group to 0 at night
# and back up in the morning, triggered by EventBridge Scheduler (IST times).

data "archive_file" "scaler" {
  type        = "zip"
  source_file = "${path.module}/../../../lambda/scale_nodegroup.py"
  output_path = "${path.module}/.build/scale_nodegroup.zip"
}

locals {
  node_group_name = split(":", module.eks.eks_managed_node_groups["default"].node_group_id)[1]
}

data "aws_iam_policy_document" "lambda_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "scaler" {
  count              = var.night_shutdown ? 1 : 0
  name               = "${local.name}-nodegroup-scaler"
  assume_role_policy = data.aws_iam_policy_document.lambda_trust.json
}

resource "aws_iam_role_policy_attachment" "scaler_logs" {
  count      = var.night_shutdown ? 1 : 0
  role       = aws_iam_role.scaler[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "scaler_eks" {
  count = var.night_shutdown ? 1 : 0
  name  = "update-nodegroup"
  role  = aws_iam_role.scaler[0].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["eks:UpdateNodegroupConfig", "eks:DescribeNodegroup"]
      Resource = module.eks.eks_managed_node_groups["default"].node_group_arn
    }]
  })
}

resource "aws_lambda_function" "scaler" {
  count            = var.night_shutdown ? 1 : 0
  function_name    = "${local.name}-nodegroup-scaler"
  role             = aws_iam_role.scaler[0].arn
  runtime          = "python3.12"
  handler          = "scale_nodegroup.handler"
  filename         = data.archive_file.scaler.output_path
  source_code_hash = data.archive_file.scaler.output_base64sha256
  timeout          = 30

  environment {
    variables = {
      CLUSTER_NAME   = module.eks.cluster_name
      NODEGROUP_NAME = local.node_group_name
      DAY_DESIRED    = tostring(var.node_desired_size)
      DAY_MAX        = "3"
    }
  }
}

resource "aws_cloudwatch_log_group" "scaler" {
  count             = var.night_shutdown ? 1 : 0
  name              = "/aws/lambda/${local.name}-nodegroup-scaler"
  retention_in_days = 14
}

# EventBridge Scheduler needs a role that may invoke the function
data "aws_iam_policy_document" "scheduler_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["scheduler.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "scheduler" {
  count              = var.night_shutdown ? 1 : 0
  name               = "${local.name}-scheduler"
  assume_role_policy = data.aws_iam_policy_document.scheduler_trust.json
}

resource "aws_iam_role_policy" "scheduler_invoke" {
  count = var.night_shutdown ? 1 : 0
  name  = "invoke-scaler"
  role  = aws_iam_role.scheduler[0].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "lambda:InvokeFunction"
      Resource = aws_lambda_function.scaler[0].arn
    }]
  })
}

resource "aws_scheduler_schedule" "night_stop" {
  count                        = var.night_shutdown ? 1 : 0
  name                         = "${local.name}-nodes-stop"
  schedule_expression          = "cron(0 22 * * ? *)"
  schedule_expression_timezone = "Asia/Kolkata"

  flexible_time_window {
    mode = "OFF"
  }

  target {
    arn      = aws_lambda_function.scaler[0].arn
    role_arn = aws_iam_role.scheduler[0].arn
    input    = jsonencode({ action = "stop" })
  }
}

resource "aws_scheduler_schedule" "morning_start" {
  count                        = var.night_shutdown ? 1 : 0
  name                         = "${local.name}-nodes-start"
  schedule_expression          = "cron(0 8 ? * MON-SAT *)"
  schedule_expression_timezone = "Asia/Kolkata"

  flexible_time_window {
    mode = "OFF"
  }

  target {
    arn      = aws_lambda_function.scaler[0].arn
    role_arn = aws_iam_role.scheduler[0].arn
    input    = jsonencode({ action = "start" })
  }
}
