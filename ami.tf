# Resolves the image from a public/private SSM parameter, e.g. /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64.
# The value moves when AWS publishes a new image; the instance ignores that change after creation (see the README, Image changes).
data "aws_ssm_parameter" "ami" {
  for_each = try(var.linux_vm.ami, null) == null && try(var.linux_vm.ami_ssm_parameter, null) != null ? { enabled = true } : {}

  name = var.linux_vm.ami_ssm_parameter
}
