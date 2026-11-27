output "object" {
  description = "Returns the full aws_instance resource object"
  value       = aws_instance.this
  sensitive   = true
}

output "id" {
  description = "Returns the ID of the instance"
  value       = aws_instance.this.id
}

output "arn" {
  description = "Returns the ARN of the instance"
  value       = aws_instance.this.arn
}

output "name" {
  description = "Returns the Name tag of the instance"
  value       = local.vm-name
}

# --- resource-specific outputs below this line ---

output "private_ip" {
  description = "Private IPv4 address of the instance"
  value       = aws_instance.this.private_ip
}

output "public_ip" {
  description = "Elastic IP when linux_vm.eip is set, otherwise the instance's auto-assigned public IP (null when none)"
  value       = try(aws_eip.this["enabled"].public_ip, aws_instance.this.public_ip)
}

output "availability_zone" {
  description = "Availability zone the instance runs in"
  value       = aws_instance.this.availability_zone
}

output "primary_network_interface_id" {
  description = "ID of the primary network interface"
  value       = aws_instance.this.primary_network_interface_id
}

output "security_group_id" {
  description = "ID of the security group created by linux_vm.security_group (null when not created)"
  value       = try(aws_security_group.this["enabled"].id, null)
}

output "iam_role_arn" {
  description = "ARN of the IAM role created by linux_vm.iam_role (null when not created)"
  value       = try(aws_iam_role.this["enabled"].arn, null)
}

output "iam_role_name" {
  description = "Name of the IAM role created by linux_vm.iam_role (null when not created)"
  value       = try(aws_iam_role.this["enabled"].name, null)
}

output "iam_instance_profile_name" {
  description = "Name of the instance profile attached to the instance (null when none)"
  value       = local.instance-profile
}

output "key_pair_name" {
  description = "Name of the key pair attached to the instance (null when none)"
  value       = local.key-name
}

output "data_volume_ids" {
  description = "Map of data_disks key to EBS volume ID"
  value       = { for k, v in aws_ebs_volume.data : k => v.id }
}

output "launch_template_id" {
  description = "ID of the launch template created by linux_vm.launch_template (null when not created)"
  value       = try(aws_launch_template.this["enabled"].id, null)
}
