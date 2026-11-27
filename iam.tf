data "aws_partition" "current" {}

locals {
  iam-policy-arns = merge(
    try(var.linux_vm.iam_role.enable_ssm, false) ? {
      ssm = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
    } : {},
    try(var.linux_vm.iam_role.managed_policy_arns, {}),
    { for k in try(var.linux_vm.iam_role.managed_policy_keys, []) : k => lookup(var.iam_policy_arns, k, null) }
  )
}

resource "aws_iam_role" "this" {
  for_each = try(var.linux_vm.iam_role, null) != null ? { enabled = true } : {}

  name = local.role-name
  assume_role_policy = try(var.linux_vm.iam_role.assume_role_policy, jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  }))
  description           = try(var.linux_vm.iam_role.description, null)
  path                  = try(var.linux_vm.iam_role.path, null)
  max_session_duration  = try(var.linux_vm.iam_role.max_session_duration, null)
  permissions_boundary  = try(var.linux_vm.iam_role.permissions_boundary, null)
  force_detach_policies = try(var.linux_vm.iam_role.force_detach_policies, null)

  # Tags - Merging tags provided by ESLZ with tags provided by the user
  tags = merge(var.tags, try(var.linux_vm.iam_role.tags, {}), local.module_tag, { Name = local.role-name })

  lifecycle {
    precondition {
      condition     = alltrue([for k in try(var.linux_vm.iam_role.managed_policy_keys, []) : contains(keys(var.iam_policy_arns), k)])
      error_message = "linux_vm.iam_role.managed_policy_keys must all be keys of iam_policy_arns (known: ${join(", ", keys(var.iam_policy_arns))})."
    }
  }
}

resource "aws_iam_instance_profile" "this" {
  for_each = try(var.linux_vm.iam_role, null) != null ? { enabled = true } : {}

  name = local.profile-name
  role = aws_iam_role.this["enabled"].name
  path = try(var.linux_vm.iam_role.profile_path, null)

  tags = merge(var.tags, try(var.linux_vm.iam_role.tags, {}), local.module_tag, { Name = local.profile-name })
}

resource "aws_iam_role_policy_attachment" "this" {
  for_each = try(var.linux_vm.iam_role, null) != null ? local.iam-policy-arns : {}

  role       = aws_iam_role.this["enabled"].name
  policy_arn = each.value
}
