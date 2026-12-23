resource "aws_vpc" "hybrid_vpc" {
  cidr_block           = "172.31.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "marcelolab-hybrid-vpc"
    Environment = "lab-plusplus"
  }
}

resource "aws_subnet" "public_subnet" {
  vpc_id            = aws_vpc.hybrid_vpc.id
  cidr_block        = "172.31.1.0/24"
  availability_zone = "us-east-1a"

  tags = {
    Name = "marcelolab-public-subnet"
    Tier = "public"
  }
}

resource "aws_subnet" "private_subnet" {
  vpc_id            = aws_vpc.hybrid_vpc.id
  cidr_block        = "172.31.2.0/24"
  availability_zone = "us-east-1a"

  tags = {
    Name = "marcelolab-private-subnet"
    Tier = "private"
  }
}

resource "aws_security_group" "hybrid_internal" {
  name        = "marcelolab-hybrid-internal-sg"
  description = "Allow internal on-prem traffic from 10.10.0.0/16"
  vpc_id      = aws_vpc.hybrid_vpc.id

  ingress {
    description = "SSH from on-prem lab"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["10.10.0.0/16"]
  }

  ingress {
    description = "HTTPS from on-prem lab"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["10.10.0.0/16"]
  }

  ingress {
    description = "ICMP ping from on-prem lab"
    from_port   = -1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = ["10.10.0.0/16"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "sg-hybrid-internal"
  }
}

resource "aws_s3_bucket" "audit_logs" {
  bucket = "marcelolab-hybrid-audit-logs"

  tags = {
    Name        = "marcelolab-hybrid-audit-logs"
    Environment = "lab-plusplus"
  }
}

resource "aws_instance" "app_node01" {
  ami                    = "ami-0c55b159cbfafe1f0"
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.private_subnet.id
  private_ip             = "172.31.2.10"
  vpc_security_group_ids = [aws_security_group.hybrid_internal.id]

  tags = {
    Name        = "aws-app-node01"
    Environment = "lab-plusplus"
  }
}

output "vpc_id" {
  value = aws_vpc.hybrid_vpc.id
}

output "ec2_private_ip" {
  value = aws_instance.app_node01.private_ip
}

output "s3_bucket_name" {
  value = aws_s3_bucket.audit_logs.id
}
