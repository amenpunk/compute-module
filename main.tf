module "vpc" {
  source             = "git::https://github.com/amenpunk/vpc-module.git?ref=v1.0.0"
  vpc_name           = "lab-vpc"
  admin_cidr         = var.admin_cidr
  enable_nat_gateway = var.enable_nat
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

resource "aws_instance" "public_ec2" {
  ami                         = data.aws_ami.amazon_linux.id
  instance_type               = "t3.micro"
  subnet_id                   = module.vpc.public_subnet[0]
  vpc_security_group_ids      = [module.vpc.public_sg]
  associate_public_ip_address = true
  user_data_replace_on_change = true
  key_name                    = aws_key_pair.lab_key.key_name
  tags = {
    Name = "Public EC2"
  }
  user_data = <<-EOF
        #!/bin/bash
        dnf install -y nginx
        systemctl start nginx
        systemctl enable nginx

        echo "<h1>Nginx funcionando en Amazon Linux 2023</h1>" > /usr/share/nginx/html/index.html
      EOF
}

resource "aws_instance" "private_ec2" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = "t3.micro"
  key_name               = aws_key_pair.lab_key.key_name
  subnet_id              = module.vpc.private_subnet[0]
  vpc_security_group_ids = [module.vpc.private_sg]
  tags = {
    Name = "Private EC2"
  }
}
