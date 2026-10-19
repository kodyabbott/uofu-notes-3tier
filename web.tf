resource "aws_instance" "web" {
  ami                    = "<insert-ubuntu-26-ami-id-here>"
  instance_type          = "t3.micro"
  key_name               = aws_key_pair.kp_public.key_name
  vpc_security_group_ids = [aws_security_group.web_sg.id]
  subnet_id              = aws_subnet.public_subnet.id
}
