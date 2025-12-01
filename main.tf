resource "aws_vpc" "myvpc" {
  cidr_block = var.cidr
}

# Subnet 1 (Public)
resource "aws_subnet" "sub1" {
  vpc_id                  = aws_vpc.myvpc.id
  cidr_block              = "10.0.0.0/20"
  availability_zone       = "eu-west-1a"
  map_public_ip_on_launch = true
}

# Subnet 2 (Public)
resource "aws_subnet" "sub2" {
  vpc_id                  = aws_vpc.myvpc.id
  cidr_block              = "10.0.16.0/20"
  availability_zone       = "eu-west-1b"
  map_public_ip_on_launch = true
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.myvpc.id
}

resource "aws_route_table" "MYRT" {
  vpc_id = aws_vpc.myvpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
}

resource "aws_route_table_association" "rta1" {
  subnet_id      = aws_subnet.sub1.id
  route_table_id = aws_route_table.MYRT.id
}

resource "aws_route_table_association" "rta2" {
  subnet_id      = aws_subnet.sub2.id
  route_table_id = aws_route_table.MYRT.id
}

resource "aws_security_group" "mysg" {
  name   = "websg"
  vpc_id = aws_vpc.myvpc.id

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# S3 Bucket (NO ACL — FIXED)
resource "aws_s3_bucket" "bucket" {
  bucket = "my-demo-project-ak-s3-01"

  tags = {
    Name = "my_bucket"
  }
}

resource "aws_s3_bucket_public_access_block" "bucket" {
  bucket = aws_s3_bucket.bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# EC2 Instances
resource "aws_instance" "s1" {
  ami                    = "ami-049442a6cf8319180"
  instance_type          = "t3.micro"
  vpc_security_group_ids = [aws_security_group.mysg.id]
  subnet_id              = aws_subnet.sub1.id
  user_data              = file("userdata.sh")
}

resource "aws_instance" "s2" {
  ami                    = "ami-049442a6cf8319180"
  instance_type          = "t3.micro"
  vpc_security_group_ids = [aws_security_group.mysg.id]
  subnet_id              = aws_subnet.sub2.id
  user_data              = file("userdata2.sh")
}

#create alb
resource "aws_alb" "myalb" {
    name = "myalb"
    internal = false
    load_balancer_type = "application"

    security_groups = [aws_security_group.mysg.id]
    subnets = [aws_subnet.sub1.id, aws_subnet.sub2.id]

   
}

resource "aws_lb_target_group" "mytg" {
    name = "MYTG"
    port = 80
    protocol = "HTTP"
    vpc_id = aws_vpc.myvpc.id

    health_check {
      path = "/"
      port = "traffic-port"
    }
 
}

resource "aws_lb_target_group_attachment" "attach1" {
    target_group_arn = aws_lb_target_group.mytg.arn
    target_id = aws_instance.s1.id
    port = 80
  
}


resource "aws_lb_target_group_attachment" "attach2" {
    target_group_arn = aws_lb_target_group.mytg.arn
    target_id = aws_instance.s2.id
    port = "80"
  
}

resource "aws_lb_listener" "listener" {
    load_balancer_arn = aws_alb.myalb.arn
    port = 80
    protocol = "HTTP"

    default_action {
      target_group_arn = aws_lb_target_group.mytg.arn
      type = "forward"
    }
  
}

output "loadbalancerdns" {
    value = aws_alb.myalb.dns_name
}