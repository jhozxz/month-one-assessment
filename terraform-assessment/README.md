# TechCorp Web Application Infrastructure Assessment

## Project Overview
**Role:** Junior Cloud Engineer
**Objective:** Deploy a highly available, secure, 3-tier web application architecture on AWS using Terraform.
**Key Components:**
- **VPC:** Custom 10.0.0.0/16 network spanning 2 Availability Zones.
- **Compute:** Bastion Host (Public), Web Servers (Private), Database Server (Private).
- **Security:** Strict Security Groups, NAT Gateways, and SSH Key authentication.
- **Automation:** Infrastructure as Code (IaC) using Terraform.

---

## 1. Prerequisites (Kali Linux Setup)

Before running Terraform, ensure your local environment is configured. Run the following commands in your terminal:

### A. Install Terraform & AWS CLI
```bash
# Update package list
sudo apt update

# Install AWS CLI
sudo apt install -y awscli

# Install Terraform
wget -O- [https://apt.releases.hashicorp.com/gpg](https://apt.releases.hashicorp.com/gpg) | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] [https://apt.releases.hashicorp.com](https://apt.releases.hashicorp.com) $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update && sudo apt install -y terraform

Configure AWS Credentials
You need an AWS Access Key ID and Secret Access Key (from IAM).

aws configure
# Prompts:
# AWS Access Key ID: [Paste Key]
# AWS Secret Access Key: [Paste Secret]
# Default region name: us-east-1
# Default output format: json


Generate SSH Key Pair
Create a key pair locally. Terraform will upload the public key to AWS so you can access the Bastion host.

# Press Enter through prompts to accept defaults and no passphrase
ssh-keygen -t rsa -b 2048 -f ~/.ssh/techcorp-key -N ""


Project Files Setup
Create a folder named terraform-assessment. Inside, create the files listed below with the provided content.

File: variables.tf

variable "region" {
  description = "AWS Region"
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "VPC CIDR Block"
  default     = "10.0.0.0/16"
}

variable "my_ip" {
  description = "Your local IP address for secure SSH access"
  type        = string
}

variable "key_name" {
  default = "techcorp-key"
}

variable "instance_type_web" {
  default = "t3.micro"
}

variable "instance_type_db" {
  default = "t3.small"
}


# File: main.tf

provider "aws" {
  region = var.region
}

data "aws_availability_zones" "available" { state = "available" }
data "aws_ami" "amazon_linux_2" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }
}

# --- VPC ---
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags = { Name = "techcorp-vpc" }
}

resource "aws_internet_gateway" "gw" {
  vpc_id = aws_vpc.main.id
  tags = { Name = "techcorp-igw" }
}

# --- Subnets ---
resource "aws_subnet" "public_1" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true
  tags = { Name = "techcorp-public-subnet-1" }
}

resource "aws_subnet" "public_2" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch = true
  tags = { Name = "techcorp-public-subnet-2" }
}

resource "aws_subnet" "private_1" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.3.0/24"
  availability_zone = data.aws_availability_zones.available.names[0]
  tags = { Name = "techcorp-private-subnet-1" }
}

resource "aws_subnet" "private_2" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.4.0/24"
  availability_zone = data.aws_availability_zones.available.names[1]
  tags = { Name = "techcorp-private-subnet-2" }
}

# --- NAT Gateways & Routes ---
resource "aws_eip" "nat_1" { domain = "vpc" }
resource "aws_nat_gateway" "nat_1" {
  allocation_id = aws_eip.nat_1.id
  subnet_id     = aws_subnet.public_1.id
  tags          = { Name = "techcorp-nat-1" }
}

resource "aws_eip" "nat_2" { domain = "vpc" }
resource "aws_nat_gateway" "nat_2" {
  allocation_id = aws_eip.nat_2.id
  subnet_id     = aws_subnet.public_2.id
  tags          = { Name = "techcorp-nat-2" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.gw.id
  }
  tags = { Name = "techcorp-public-rt" }
}

resource "aws_route_table_association" "pub_1" {
  subnet_id      = aws_subnet.public_1.id
  route_table_id = aws_route_table.public.id
}
resource "aws_route_table_association" "pub_2" {
  subnet_id      = aws_subnet.public_2.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private_1" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat_1.id
  }
  tags = { Name = "techcorp-private-rt-1" }
}
resource "aws_route_table_association" "priv_1" {
  subnet_id      = aws_subnet.private_1.id
  route_table_id = aws_route_table.private_1.id
}

resource "aws_route_table" "private_2" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat_2.id
  }
  tags = { Name = "techcorp-private-rt-2" }
}
resource "aws_route_table_association" "priv_2" {
  subnet_id      = aws_subnet.private_2.id
  route_table_id = aws_route_table.private_2.id
}

# --- Security Groups ---
resource "aws_security_group" "bastion_sg" {
  name        = "bastion-sg"
  vpc_id      = aws_vpc.main.id
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "web_sg" {
  name        = "web-sg"
  vpc_id      = aws_vpc.main.id
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion_sg.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "db_sg" {
  name        = "db-sg"
  vpc_id      = aws_vpc.main.id
  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.web_sg.id]
  }
  ingress {
    from_port       = 3306 # Required by assessment text, though we use Postgres
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.web_sg.id]
  }
  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion_sg.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# --- Instances ---
resource "aws_key_pair" "deployer" {
  key_name   = var.key_name
  public_key = file("~/.ssh/techcorp-key.pub")
}

resource "aws_instance" "bastion" {
  ami                         = data.aws_ami.amazon_linux_2.id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.public_1.id
  vpc_security_group_ids      = [aws_security_group.bastion_sg.id]
  key_name                    = aws_key_pair.deployer.key_name
  associate_public_ip_address = true
  tags                        = { Name = "TechCorp-Bastion" }
}

resource "aws_instance" "web_1" {
  ami                    = data.aws_ami.amazon_linux_2.id
  instance_type          = var.instance_type_web
  subnet_id              = aws_subnet.private_1.id
  vpc_security_group_ids = [aws_security_group.web_sg.id]
  user_data              = file("user_data/web_server_setup.sh")
  tags                   = { Name = "TechCorp-Web-1" }
}

resource "aws_instance" "web_2" {
  ami                    = data.aws_ami.amazon_linux_2.id
  instance_type          = var.instance_type_web
  subnet_id              = aws_subnet.private_2.id
  vpc_security_group_ids = [aws_security_group.web_sg.id]
  user_data              = file("user_data/web_server_setup.sh")
  tags                   = { Name = "TechCorp-Web-2" }
}

resource "aws_instance" "db_server" {
  ami                    = data.aws_ami.amazon_linux_2.id
  instance_type          = var.instance_type_db
  subnet_id              = aws_subnet.private_1.id
  vpc_security_group_ids = [aws_security_group.db_sg.id]
  user_data              = file("user_data/db_server_setup.sh")
  tags                   = { Name = "TechCorp-DB" }
}

# --- Load Balancer ---
resource "aws_lb" "web_alb" {
  name               = "techcorp-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.web_sg.id]
  subnets            = [aws_subnet.public_1.id, aws_subnet.public_2.id]
}

resource "aws_lb_target_group" "web_tg" {
  name     = "techcorp-web-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = aws_vpc.main.id
  health_check {
    path = "/"
    healthy_threshold = 2
  }
}

resource "aws_lb_listener" "front_end" {
  load_balancer_arn = aws_lb.web_alb.arn
  port              = "80"
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web_tg.arn
  }
}

resource "aws_lb_target_group_attachment" "web_1" {
  target_group_arn = aws_lb_target_group.web_tg.arn
  target_id        = aws_instance.web_1.id
  port             = 80
}

resource "aws_lb_target_group_attachment" "web_2" {
  target_group_arn = aws_lb_target_group.web_tg.arn
  target_id        = aws_instance.web_2.id
  port             = 80
}

# File: user_data/web_server_setup.sh


#!/bin/bash
yum update -y
yum install -y httpd
systemctl start httpd
systemctl enable httpd
INSTANCE_ID=$(curl -s [http://169.254.169.254/latest/meta-data/instance-id](http://169.254.169.254/latest/meta-data/instance-id))
AZ=$(curl -s [http://169.254.169.254/latest/meta-data/placement/availability-zone](http://169.254.169.254/latest/meta-data/placement/availability-zone))
echo "<h1>Hello from TechCorp</h1><p>ID: $INSTANCE_ID</p><p>AZ: $AZ</p>" > /var/www/html/index.html

# Enable Password Auth
echo "TechCorpPass123!" | passwd --stdin ec2-user
sed -i 's/PasswordAuthentication no/PasswordAuthentication yes/g' /etc/ssh/sshd_config
systemctl restart sshd



##File: user_data/db_server_setup.sh

#!/bin/bash
yum update -y
amazon-linux-extras enable postgresql14
yum install -y postgresql-server
postgresql-setup initdb
systemctl start postgresql
systemctl enable postgresql

# Enable Password Auth
echo "TechCorpPass123!" | passwd --stdin ec2-user
sed -i 's/PasswordAuthentication no/PasswordAuthentication yes/g' /etc/ssh/sshd_config
systemctl restart sshd


Deployment Instructions
Step 1: Set Your IP Variable
Create a terraform.tfvars file to store your sensitive IP address. This restricts the Bastion SSH access to ONLY your machine.

Find your public IP:

Bash

curl ifconfig.me
Create terraform.tfvars:

Terraform

# terraform.tfvars
my_ip = "YOUR_PUBLIC_IP/32"
# Example: my_ip = "192.168.1.50/32"
Step 2: Deploy Infrastructure
Run the following Terraform commands:

Bash

# Initialize Terraform
terraform init

# Validate the code
terraform validate

# Plan the deployment
terraform plan

# Apply the deployment
terraform apply -auto-approve
Wait approximately 3-5 minutes for the NAT Gateways to provision.

4. Verification & Evidence
Once terraform apply finishes, use the Outputs to verify the setup.

Web Access (ALB):

Copy the alb_dns_name URL.

Open in a browser. You should see the HTML page with the Instance ID.

Screenshot this page.

Bastion Access:

Connect via SSH:

Bash

ssh -i ~/.ssh/techcorp-key ec2-user@<BASTION_PUBLIC_IP>
Screenshot the connection.

Private Server Access (Jump Host):

From the Bastion terminal, connect to a Web or DB server using the private IP and the password TechCorpPass123!:

Bash

ssh ec2-user@10.0.3.x  # Replace with actual private IP
Screenshot the successful jump.

Database Status:

On the DB server:

Bash

systemctl status postgresql
Screenshot the active status.

5. Cleanup Instructions
To avoid incurring AWS costs, destroy the infrastructure immediately after your assessment is complete and you have gathered your screenshots.

Bash

terraform destroy -auto-approve
