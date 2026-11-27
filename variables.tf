variable "tags" {
  description = "Tags applied to all resources (merged with linux_vm.tags)"
  type        = map(string)
  default     = {}
}

variable "env" {
  description = "(Required) env value used in name generation"
  type        = string
}

variable "userDefinedString" {
  description = "(Required) UserDefinedString part of the name of the Linux VM"
  type        = string

  validation {
    condition     = can(regex("[0-9A-Za-z]", var.userDefinedString))
    error_message = "userDefinedString must contain at least one letter or digit."
  }
}

variable "vpc_ids" {
  description = "Optional map of VPC key to its ID. Resolves linux_vm.vpc_key. e.g. { for k, v in module.vpc : k => v.id }"
  type        = map(string)
  default     = {}
}

variable "subnet_ids" {
  description = "Optional map of VPC key to a map of subnet key to its ID. Resolves linux_vm.subnet_key within the VM's VPC. e.g. { for k, v in module.vpc : k => v.subnet_ids }"
  type        = map(map(string))
  default     = {}
}

variable "iam_policy_arns" {
  description = "Optional map of policy key to its ARN. Resolves linux_vm.iam_role.managed_policy_keys. e.g. { for k, v in module.iam_policy : k => v.arn }"
  type        = map(string)
  default     = {}
}

variable "user_data" {
  description = "Plain-text user data (cloud-init or shell script) for the VM. Mutually exclusive with linux_vm.user_data_base64."
  type        = string
  default     = null
}

variable "linux_vm" {
  description = "(Required) Object describing the Linux VM (see TFVars Parameters in the README). Optional `name` key overrides the auto-derived name."
  type        = any
  default     = {}
}
