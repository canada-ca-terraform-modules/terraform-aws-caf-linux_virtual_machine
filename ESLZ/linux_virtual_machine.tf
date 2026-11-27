terraform {
  required_version = ">= 1.9"
}

variable "linux_vms" {
  description = "Linux VM instances to deploy"
  type        = any
  default     = {}
}

variable "vpc_ids" {
  description = "Map of VPC config-name to its ID, e.g. { for k, v in module.vpc : k => v.id }. A VM picks one with vpc_key."
  type        = map(string)
  default     = {}
}

variable "subnet_ids" {
  description = "Map of VPC config-name to a map of subnet config-name to its ID, e.g. { for k, v in module.vpc : k => v.subnet_ids }. A VM picks a subnet with subnet_key."
  type        = map(map(string))
  default     = {}
}

module "linux_virtual_machine" {
  source   = "github.com/canada-ca-terraform-modules/terraform-aws-caf-linux_virtual_machine.git?ref=v1.1.0"
  for_each = var.linux_vms

  userDefinedString = each.key
  env               = var.env
  vpc_ids           = var.vpc_ids
  subnet_ids        = var.subnet_ids
  user_data         = try(each.value.user_data_file, null) != null ? file("${path.cwd}/${each.value.user_data_file}") : try(each.value.user_data, null)
  linux_vm          = each.value
  tags              = var.tags
}
