module "vpc" {
  source                = "git::https://github.com/amenpunk/vpc-module.git?ref=v1.0.0"
  vpc_name              = "lab-vpc"
  admin_cidr            = var.admin_cidr
  enable_nat_gateway    = var.enable_nat
  allowed_ports_private = ["8080", "22", "3306"]
}


data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}
resource "aws_key_pair" "lab_key" {
  key_name   = "lab-ec2-key"
  public_key = file("~/.ssh/lab_ec2.pub")
}

resource "random_password" "db_password" {
  length           = 16
  special          = true
  override_special = "!@#%^&*-_=+"
}


resource "aws_secretsmanager_secret" "db_credentials" {
  name                    = "db_credentials"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "db_secrets" {
  secret_id     = aws_secretsmanager_secret.db_credentials.id
  secret_string = local.db_credentials
}

locals {
  db_credentials = jsonencode({
    username = "tf_user"
    password = random_password.db_password.result
    hostname = aws_instance.private_ec2.private_ip
    port     = 3306
    dbname   = "lab_db"
  })
}

resource "aws_ssm_parameter" "ssm_message" {
  name  = "/terraform/app/greating"
  type  = "String"
  value = "temp"
}

# NOTE: conservado para documentacion unicamente
# import {
#   to = aws_ssm_parameter.ssm_message
#   id = "/terraform/app/greating"
# }

resource "aws_instance" "web_public" {
  ami                         = data.aws_ami.amazon_linux.id
  instance_type               = "t3.micro"
  subnet_id                   = module.vpc.public_subnet[0]
  vpc_security_group_ids      = [module.vpc.public_sg]
  iam_instance_profile        = aws_iam_instance_profile.ec2_instance_profile.name
  associate_public_ip_address = true
  user_data_replace_on_change = true
  key_name                    = aws_key_pair.lab_key.key_name
  tags = {
    Name = "Public EC2"
  }
  lifecycle {
    create_before_destroy = false
    ignore_changes        = [tags["LastChecked"]]
    replace_triggered_by = [
      aws_instance.private_ec2
    ]
  }
  user_data = templatefile("${path.module}/scripts/web_userdata.sh.tftpl", {
    private_ip = aws_instance.private_ec2.private_ip
    secret_arn = aws_secretsmanager_secret.db_credentials.arn
    aws_region = var.aws_region
  })
}

resource "aws_instance" "private_ec2" {
  ami                         = data.aws_ami.amazon_linux.id
  instance_type               = "t3.micro"
  key_name                    = aws_key_pair.lab_key.key_name
  subnet_id                   = module.vpc.private_subnet[0]
  vpc_security_group_ids      = [module.vpc.private_sg]
  iam_instance_profile        = aws_iam_instance_profile.ec2_instance_profile.name
  user_data_replace_on_change = true
  private_ip                  = "10.0.3.10"
  tags = {
    Name = "Private EC2"
  }
  user_data = templatefile("${path.module}/scripts/private_userdata.sh.tftpl", {
    secret_arn = aws_secretsmanager_secret.db_credentials.arn
    aws_region = var.aws_region
  })
}

moved {
  from = aws_instance.public_ec2
  to   = aws_instance.web_public
}
