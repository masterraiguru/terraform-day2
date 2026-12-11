##Creation of VPC
resource "aws_vpc" "dev" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "dev"
  }
}

##Creation of Subnets
# dev-1 = public subnet
resource "aws_subnet" "dev-1" {
  cidr_block              = "10.0.0.0/24"
  vpc_id                  = aws_vpc.dev.id
  map_public_ip_on_launch = true

  tags = {
    Name = "dev-public-subnet"
  }
}

# dev-2 = private subnet
resource "aws_subnet" "dev-2" {
  cidr_block = "10.0.1.0/24"
  vpc_id     = aws_vpc.dev.id

  tags = {
    Name = "dev-private-subnet"
  }
}

##Creation of Igw
resource "aws_internet_gateway" "Dev" {
  vpc_id = aws_vpc.dev.id

  tags = {
    Name = "dev-igw"
  }
}

##Creation of Public RouteTable
resource "aws_route_table" "dev" {
  vpc_id = aws_vpc.dev.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.Dev.id
  }

  tags = {
    Name = "dev-public-rt"
  }
}

##Creation of RouteTable associations (public)
resource "aws_route_table_association" "Dev" {
  route_table_id = aws_route_table.dev.id
  subnet_id      = aws_subnet.dev-1.id
}

##Creation of Elastic IP for NAT
resource "aws_eip" "dev" {
  domain = "vpc"

  tags = {
    Name = "dev-nat-eip"
  }
}

##Creation of NAT Gateway (must be in the PUBLIC subnet)
resource "aws_nat_gateway" "dev" {
  allocation_id = aws_eip.dev.id
  subnet_id     = aws_subnet.dev-1.id

  tags = {
    Name = "dev-nat"
  }

  depends_on = [aws_internet_gateway.Dev]
}

##Creation of Private RouteTable
resource "aws_route_table" "dev-private" {
  vpc_id = aws_vpc.dev.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.dev.id
  }

  tags = {
    Name = "dev-private-rt"
  }
}

##Creation of RouteTable associations (private)
resource "aws_route_table_association" "dev-private" {
  route_table_id = aws_route_table.dev-private.id
  subnet_id      = aws_subnet.dev-2.id
}

##Creation of Security Group
resource "aws_security_group" "dev" {
  name        = "dev-sg"
  description = "Allow SSH and HTTP"
  vpc_id      = aws_vpc.dev.id

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "dev-sg"
  }
}

##Latest Amazon Linux 2023 AMI
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023*-x86_64"]
  }
}

##Creation of Instance (public subnet)
resource "aws_instance" "dev" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = "t2.micro"
  subnet_id              = aws_subnet.dev-1.id
  vpc_security_group_ids = [aws_security_group.dev.id]
  # key_name             = "your-key-pair-name"   # uncomment for SSH

  tags = {
    Name = "dev-instance"
  }
}

##Optional: instance in the private subnet (uses NAT for internet)
resource "aws_instance" "dev-private" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = "t2.micro"
  subnet_id              = aws_subnet.dev-2.id
  vpc_security_group_ids = [aws_security_group.dev.id]

  tags = {
    Name = "dev-private-instance"
  }

  depends_on = [aws_nat_gateway.dev]
}