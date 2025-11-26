variable "region" {
  description = "The AWS region to deploy resources"
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  default     = "10.0.0.0/16"
}

variable "my_ip" {
  description = "Your public IP address for Bastion SSH access (e.g., 1.2.3.4/32)"
  type        = string
}

variable "instance_type_web" {
  default = "t3.micro"
}

variable "instance_type_db" {
  default = "t3.small"
}

variable "key_name" {
  description = "Name of the SSH key pair to use for the Bastion"
  type        = string
  default     = "techcorp-key"
}
