resource "aws_instance" "bastion" {
  ami                         = "<insert-ubuntu-26-ami-id-here>"
  instance_type               = "t3.micro"
  key_name                    = aws_key_pair.kp_public.key_name
  security_groups             = [aws_security_group.bastion_sg.id]
  subnet_id                   = aws_subnet.public_subnet.id
  associate_public_ip_address = true

}
