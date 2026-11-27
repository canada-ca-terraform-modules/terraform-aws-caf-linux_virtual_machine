resource "aws_key_pair" "this" {
  for_each = try(var.linux_vm.key_pair, null) != null ? { enabled = true } : {}

  key_name   = local.key-pair-name
  public_key = var.linux_vm.key_pair.public_key

  # Tags - Merging tags provided by ESLZ with tags provided by the user
  tags = merge(var.tags, try(var.linux_vm.key_pair.tags, {}), local.module_tag, { Name = local.key-pair-name })
}
