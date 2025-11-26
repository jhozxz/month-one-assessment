#!/bin/bash
# Update system
yum update -y

# Install PostgreSQL (Amazon Linux 2 extras)
amazon-linux-extras enable postgresql14
yum install -y postgresql-server postgresql-contrib
postgresql-setup initdb
systemctl start postgresql
systemctl enable postgresql

# ENABLE PASSWORD AUTH (Per Assessment Requirement)
echo "TechCorpPass123!" | passwd --stdin ec2-user
sed -i 's/PasswordAuthentication no/PasswordAuthentication yes/g' /etc/ssh/sshd_config
systemctl restart sshd
