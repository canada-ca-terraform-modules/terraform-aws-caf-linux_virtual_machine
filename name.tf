## Names follow Documentation/Standards/AWS-Naming-and-Tagging-Suffixes.md: <env>-<userDefinedString>-<suffix>.
## Limits come from references/naming-rules.md: IAM role <=64, instance profile <=128,
## launch template <=128, security group <=255 (must not start with "sg-"), key pair <=255,
## and <=256 for Name tags. The shared base is capped at 50 so every suffix fits the IAM role limit.
locals {
  name-regex     = "/[^0-9a-z-]/"
  env-compliant  = replace(lower(var.env), local.name-regex, "")
  name-compliant = replace(lower(var.userDefinedString), local.name-regex, "")

  # Truncate, then trim: the cut (or an empty env) can leave a leading/trailing hyphen.
  base-name-auto = trim(substr("${local.env-compliant}-${local.name-compliant}", 0, 50), "-")

  vm-name-custom = trim(substr(replace(try(lower(var.linux_vm.name), ""), local.name-regex, ""), 0, 255), "-")
  vm-name        = local.vm-name-custom != "" ? local.vm-name-custom : "${local.base-name-auto}-ec2"
  base-name      = local.vm-name-custom != "" ? trim(substr(local.vm-name-custom, 0, 50), "-") : local.base-name-auto

  sg-name-custom = trim(substr(replace(try(lower(var.linux_vm.security_group.name), ""), local.name-regex, ""), 0, 255), "-")
  sg-name-base   = local.sg-name-custom != "" ? local.sg-name-custom : "${local.base-name}-sg"
  sg-name        = replace(local.sg-name-base, "/^sg-/", "sg0-")

  role-name-custom = trim(substr(replace(try(lower(var.linux_vm.iam_role.name), ""), local.name-regex, ""), 0, 64), "-")
  role-name        = local.role-name-custom != "" ? local.role-name-custom : "${local.base-name}-role"

  profile-name-custom = trim(substr(replace(try(lower(var.linux_vm.iam_role.profile_name), ""), local.name-regex, ""), 0, 128), "-")
  profile-name        = local.profile-name-custom != "" ? local.profile-name-custom : "${local.base-name}-profile"

  key-pair-name-custom = trim(substr(replace(try(lower(var.linux_vm.key_pair.name), ""), local.name-regex, ""), 0, 255), "-")
  key-pair-name        = local.key-pair-name-custom != "" ? local.key-pair-name-custom : "${local.base-name}-key"

  lt-name-custom = trim(substr(replace(try(lower(var.linux_vm.launch_template.name), ""), local.name-regex, ""), 0, 128), "-")
  lt-name        = local.lt-name-custom != "" ? local.lt-name-custom : "${local.base-name}-lt"

  eip-name-custom = trim(substr(replace(try(lower(var.linux_vm.eip.name), ""), local.name-regex, ""), 0, 255), "-")
  eip-name        = local.eip-name-custom != "" ? local.eip-name-custom : "${local.base-name}-eip"

  # Data disk Name tags: <base>-ebs-<key>, or the per-disk `name` override.
  data-disk-names = {
    for k, v in try(var.linux_vm.data_disks, {}) : k => (
      trim(substr(replace(try(lower(v.name), ""), local.name-regex, ""), 0, 255), "-") != ""
      ? trim(substr(replace(try(lower(v.name), ""), local.name-regex, ""), 0, 255), "-")
      : trim(substr("${local.base-name}-ebs-${replace(lower(k), local.name-regex, "")}", 0, 255), "-")
    )
  }
}
