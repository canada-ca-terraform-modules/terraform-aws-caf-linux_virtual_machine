resource "aws_eip" "this" {
  for_each = try(var.linux_vm.eip, null) != null ? { enabled = true } : {}

  domain                   = "vpc"
  address                  = try(var.linux_vm.eip.address, null)
  customer_owned_ipv4_pool = try(var.linux_vm.eip.customer_owned_ipv4_pool, null)
  ipam_pool_id             = try(var.linux_vm.eip.ipam_pool_id, null)
  network_border_group     = try(var.linux_vm.eip.network_border_group, null)
  public_ipv4_pool         = try(var.linux_vm.eip.public_ipv4_pool, null)

  # Tags - Merging tags provided by ESLZ with tags provided by the user
  tags = merge(var.tags, try(var.linux_vm.eip.tags, {}), local.module_tag, { Name = local.eip-name })

  dynamic "timeouts" {
    for_each = try(var.linux_vm.eip.timeouts, null) != null ? [var.linux_vm.eip.timeouts] : []
    content {
      read   = try(timeouts.value.read, null)
      update = try(timeouts.value.update, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}

resource "aws_eip_association" "this" {
  for_each = try(var.linux_vm.eip, null) != null ? { enabled = true } : {}

  allocation_id       = aws_eip.this["enabled"].id
  instance_id         = aws_instance.this.id
  allow_reassociation = try(var.linux_vm.eip.allow_reassociation, null)
  private_ip_address  = try(var.linux_vm.eip.associate_with_private_ip, null)
}
