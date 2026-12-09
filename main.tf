module "vpc" {
  source                = "git::https://github.com/amenpunk/vpc-module.git?ref=v1.0.0"
  vpc_name              = "lab-vpc"
  admin_cidr            = var.admin_cidr
  enable_nat_gateway    = var.enable_nat
  allowed_ports_private = ["8080"]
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
  user_data = <<-EOF
      #!/bin/bash
      dnf install -y nginx
      cat << 'CONF' > /etc/nginx/conf.d/proxy.conf
      server {
        listen 80;
        location / {
          proxy_pass http://${aws_instance.private_ec2.private_ip}:8080;
        }
      }
      CONF
      rm -f /etc/nginx/nginx.conf.default
      sed -i 's/listen       80;/listen       8081;/g' /etc/nginx/nginx.conf
      systemctl enable --now nginx
    EOF
}

resource "aws_instance" "private_ec2" {
  ami                         = data.aws_ami.amazon_linux.id
  instance_type               = "t3.micro"
  key_name                    = aws_key_pair.lab_key.key_name
  subnet_id                   = module.vpc.private_subnet[0]
  vpc_security_group_ids      = [module.vpc.private_sg]
  user_data_replace_on_change = true
  private_ip                  = "10.0.3.10"
  lifecycle {
    replace_triggered_by = [
      aws_ssm_parameter.ssm_message
    ]
  }
  tags = {
    Name = "Private EC2"
  }
  user_data = <<-EOF
      #!/bin/bash
      mkdir -p /opt/app
      echo "<h1>Respuesta desde EC2 Privada: $(hostname -f) ${aws_ssm_parameter.ssm_message.value}</h1>" > /opt/app/index.html
      nohup python3 -m http.server 8080 --directory /opt/app > /var/log/app.log 2>&1 &
    EOF
}

moved {
  from = aws_instance.public_ec2
  to   = aws_instance.web_public
}
