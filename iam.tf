data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "ec2_asume_role" {
  statement {
    sid    = "AllowEC2ToAssumeRole"
    effect = "Allow"
    actions = [
      "sts:AssumeRole",
    ]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "ec2_ssm_params" {
  statement {
    sid    = "AllowSSMParameterRead"
    effect = "Allow"
    actions = [
      "ssm:GetParameter",
      "ssm:GetParameters",
      "ssm:GetParametersByPath",
    ]
    resources = [
      "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:parameter/terraform/app/*",
    ]
  }
}

data "aws_iam_policy_document" "ec2_secrets_read" {
  statement {
    sid    = "AllowDBSecretRead"
    effect = "Allow"
    actions = [
      "secretsmanager:GetSecretValue",
    ]
    resources = [
      aws_secretsmanager_secret.db_credentials.arn,
    ]
  }
}

data "aws_iam_policy_document" "lambda_asume_role" {
  statement {
    sid    = "AllowLambdaToAssumeRole"
    effect = "Allow"
    actions = [
      "sts:AssumeRole",
    ]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }

  # poligica para procesar eventos cuando se cree la cola
}

resource "aws_iam_role" "ec2_exec_role" {
  name               = "lab-ec2-role"
  description        = "Role to allow EC2 to asume role"
  assume_role_policy = data.aws_iam_policy_document.ec2_asume_role.json
}

resource "aws_iam_role" "lambda_exec_role" {
  name               = "lab-lambda-role"
  description        = "Role to allow Lambda to asume role"
  assume_role_policy = data.aws_iam_policy_document.lambda_asume_role.json
}

resource "aws_iam_role_policy" "ec2_ssm_params_policy" {
  name   = "ec2-ssm-parameter-read"
  role   = aws_iam_role.ec2_exec_role.id
  policy = data.aws_iam_policy_document.ec2_ssm_params.json
}


resource "aws_iam_role_policy" "ec2_secrets_read_policy" {
  name   = "ec2-db-secret-read"
  role   = aws_iam_role.ec2_exec_role.id
  policy = data.aws_iam_policy_document.ec2_secrets_read.json
}

resource "aws_iam_role_policy_attachment" "ssm_role_attach" {
  role       = aws_iam_role.ec2_exec_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ec2_instance_profile" {
  name = "role-ec2-instance-profile"
  role = aws_iam_role.ec2_exec_role.name
}
