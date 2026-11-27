resource "aws_security_group" "this" {
  for_each = try(var.linux_vm.security_group, null) != null ? { enabled = true } : {}

  name                   = local.sg-name
  description            = try(var.linux_vm.security_group.description, "Managed by Terraform")
  vpc_id                 = local.vpc-id
  revoke_rules_on_delete = try(var.linux_vm.security_group.revoke_rules_on_delete, null)

  # Tags - Merging tags provided by ESLZ with tags provided by the user
  tags = merge(var.tags, try(var.linux_vm.security_group.tags, {}), local.module_tag, { Name = local.sg-name })

  dynamic "timeouts" {
    for_each = try(var.linux_vm.security_group.timeouts, null) != null ? [var.linux_vm.security_group.timeouts] : []
    content {
      create = try(timeouts.value.create, null)
      delete = try(timeouts.value.delete, null)
    }
  }

  lifecycle {
    precondition {
      condition     = local.vpc-id != null
      error_message = "linux_vm.security_group needs a VPC: set linux_vm.vpc_id, or linux_vm.vpc_key present in vpc_ids."
    }
  }
}

resource "aws_vpc_security_group_ingress_rule" "this" {
  for_each = try(var.linux_vm.security_group.ingress_rules, {})

  security_group_id            = aws_security_group.this["enabled"].id
  ip_protocol                  = each.value.ip_protocol
  from_port                    = try(each.value.from_port, null)
  to_port                      = try(each.value.to_port, null)
  cidr_ipv4                    = try(each.value.cidr_ipv4, null)
  cidr_ipv6                    = try(each.value.cidr_ipv6, null)
  prefix_list_id               = try(each.value.prefix_list_id, null)
  referenced_security_group_id = try(each.value.referenced_security_group_id, null)
  description                  = try(each.value.description, null)
  tags                         = merge(var.tags, try(each.value.tags, {}), local.module_tag, { Name = "${local.sg-name}-in-${each.key}" })
}

resource "aws_vpc_security_group_egress_rule" "this" {
  for_each = merge(
    try(var.linux_vm.security_group.allow_all_egress, false) ? {
      allow-all-egress = { ip_protocol = "-1", cidr_ipv4 = "0.0.0.0/0", description = "Allow all outbound traffic" }
    } : {},
    try(var.linux_vm.security_group.egress_rules, {})
  )

  security_group_id            = aws_security_group.this["enabled"].id
  ip_protocol                  = each.value.ip_protocol
  from_port                    = try(each.value.from_port, null)
  to_port                      = try(each.value.to_port, null)
  cidr_ipv4                    = try(each.value.cidr_ipv4, null)
  cidr_ipv6                    = try(each.value.cidr_ipv6, null)
  prefix_list_id               = try(each.value.prefix_list_id, null)
  referenced_security_group_id = try(each.value.referenced_security_group_id, null)
  description                  = try(each.value.description, null)
  tags                         = merge(var.tags, try(each.value.tags, {}), local.module_tag, { Name = "${local.sg-name}-out-${each.key}" })
}
