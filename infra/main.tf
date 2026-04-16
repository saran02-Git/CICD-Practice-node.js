terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "ap-south-1"
  # why: AWS resources create panna namma target region set pannrom
}

# -------- Default VPC data source --------
data "aws_vpc" "default" {
  default = true
  # why: practice project-ku default VPC use pannina setup easy aagum
}

# -------- Get subnets from default VPC --------
data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
  # why: default VPC-kulla irukkara subnet IDs fetch pannrom; EC2-ku onnu venum
}

# -------- Security Group for Jenkins --------
resource "aws_security_group" "jenkins_sg" {
  name        = "jenkins-sg"
  description = "Security group for Jenkins server"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "Allow SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    # why: practice-ku SSH allow pannrom; real prod-la un IP mattum allow panna better
  }

  ingress {
    description = "Allow Jenkins UI"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    # why: browser-la Jenkins web UI access panna 8080 open pannanum
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    # why: internet package download, updates, plugin installs-ku outbound allow
  }

  tags = {
    Name = "jenkins-sg"
  }
}

# -------- Jenkins EC2 instance --------
resource "aws_instance" "jenkins_server" {
  ami                    = "ami-0f58b397bc5c1f2e8"
  instance_type          = "t3.small"
  subnet_id              = data.aws_subnets.default.ids[0]
  vpc_security_group_ids = [aws_security_group.jenkins_sg.id]
  key_name               = "projecty-key"
  # why: existing EC2 key pair name kudukkanum so later SSH panna mudiyum

  user_data = <<-EOF
              #!/bin/bash
              apt-get update -y
              apt-get install -y fontconfig openjdk-17-jre wget gnupg

              wget -O /usr/share/keyrings/jenkins-keyring.asc \
                https://pkg.jenkins.io/debian-stable/jenkins.io-2023.key

              echo "deb [signed-by=/usr/share/keyrings/jenkins-keyring.asc]" \
                https://pkg.jenkins.io/debian-stable binary/ > \
                /etc/apt/sources.list.d/jenkins.list

              apt-get update -y
              apt-get install -y jenkins
              systemctl enable jenkins
              systemctl start jenkins
              EOF
  # why: instance boot aagumbodhe Java + Jenkins auto install aagum; manual setup kammi

  tags = {
    Name = "jenkins-server"
  }
}