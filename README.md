# terraform-aws-caf-linux_virtual_machine

Linux EC2 instance for the ESLZ AWS landing zones, with the supporting resources most VMs need. Structure follows `terraform-azurerm-caf-linux_virtual_machineV2`.

Aligned with [aws provider 6.68.0](https://registry.terraform.io/providers/hashicorp/aws/6.68.0/docs/resources/instance): every `aws_instance` argument and nested block is reachable through the single `linux_vm` object.

## Scope

| Always created | Created when the key is set |
| --- | --- |
| `aws_instance` | `security_group` (+ ingress/egress rules), `iam_role` (+ instance profile, policy attachments), `key_pair`, `data_disks` (volumes + attachments), `eip` (+ association), `launch_template` |

Resources outside the `aws_instance` prefix that are included here because they are created and consumed with the VM: security group and rules, IAM role/profile, EBS volumes/attachments, EIP, key pair and launch template.

Excluded on purpose:

- `aws_iam_role` inline policies: the `inline_policy` block is deprecated; attach managed policies instead.
- `aws_network_interface_attachment` (the replacement AWS suggests for the deprecated `network_interface` block): out of scope; `network_interfaces` still works.
- `aws_instance` `region` argument: set the region on the provider.

Secure defaults: IMDSv2 required, encrypted gp3 root and data volumes, no public IP, and no implicit outbound security group rule.

## Usage

```hcl
module "linux_virtual_machine" {
  source   = "github.com/canada-ca-terraform-modules/terraform-aws-caf-linux_virtual_machine.git?ref=v1.1.0"
  for_each = var.linux_vms

  userDefinedString = each.key
  env               = var.env
  vpc_ids           = { for k, v in module.vpc : k => v.id }
  subnet_ids        = { for k, v in module.vpc : k => v.subnet_ids }
  user_data         = try(each.value.user_data_file, null) != null ? file("${path.cwd}/${each.value.user_data_file}") : null
  linux_vm          = each.value
  tags              = var.tags
}
```

Each VM sets `vpc_key` and `subnet_key` (a key of that VPC's subnets). The module resolves them through `vpc_ids` (VPC key to ID) and `subnet_ids` (VPC key to subnet key to ID). A literal `subnet_id` or `vpc_id` on the VM wins. A `subnet_key` without a valid `vpc_key`, or an unknown `subnet_key`, fails the plan.

Naming: `<env>-<userDefinedString>-<suffix>` using the suffixes from `Documentation/Standards/AWS-Naming-and-Tagging-Suffixes.md` (`ec2`, `sg`, `role`, `profile`, `key`, `lt`, `eip`, `ebs`). Set `linux_vm.name` to replace the instance name; dependent resources then derive from it. See `ESLZ/linux_virtual_machine.tfvars` for a complete example.

## TFVars Parameters

### Instance (`linux_vm`)

| Key | Type | Required | Default |
| --- | --- | --- | --- |
| name | string, custom instance name (lowercased; only `a-z0-9-` kept) | No | `<env>-<userDefinedString>-ec2` |
| vpc_key | key in `vpc_ids` | One of `vpc_key` or `vpc_id` | n/a |
| vpc_id | literal VPC ID, overrides `vpc_key` | See above | n/a |
| subnet_key | key of a subnet under the VM's VPC in `subnet_ids` | One of `subnet_key` or `subnet_id` | n/a |
| subnet_id | literal subnet ID, overrides `subnet_key` | See above | n/a |
| ami | AMI ID; read only when the instance is created (see Image changes) | One of `ami`, `ami_ssm_parameter`, or a launch template | n/a |
| ami_ssm_parameter | SSM parameter name that holds an AMI ID, read only when the instance is created; ignored when `ami` is set | See above | n/a |
| instance_type | string | No | `t3.micro` (none when a launch template is used) |
| associate_public_ip_address | true,false | No | false |
| availability_zone, private_ip, secondary_private_ips, ipv6_address_count, ipv6_addresses, enable_primary_ipv6, source_dest_check | see provider docs | No | provider default |
| vpc_security_group_ids | list of SG IDs, merged with the created group | No | [] |
| iam_instance_profile | existing profile name; ignored when `iam_role` is set | No | null |
| key_name | existing key pair name; ignored when `key_pair` is set | No | null |
| monitoring, ebs_optimized, disable_api_termination, disable_api_stop, instance_initiated_shutdown_behavior, hibernation, get_password_data, force_destroy | see provider docs | No | provider default |
| tenancy, host_id, host_resource_group_arn, placement_group, placement_group_id, placement_partition_number | see provider docs | No | provider default |
| user_data_base64, user_data_replace_on_change | see provider docs; `user_data_base64` and the `user_data` variable are mutually exclusive | No | null |
| volume_tags | map of strings: tags of every volume, merged over the provider's default tags and the module's `tags`; cannot be set with a block device's `tags` | No | null (each block device carries the default and module tags instead) |
| tags | map of strings | No | {} |
| root_block_device | `delete_on_termination`, `encrypted`, `iops`, `kms_key_id`, `throughput`, `volume_size`, `volume_type`, `tags` (merged over the provider's default tags and the module's `tags`, its own winning) | No | `encrypted = true`, `volume_type = "gp3"` |
| ebs_block_devices | list of `device_name` (required), `delete_on_termination`, `encrypted` (default true), `iops`, `kms_key_id`, `snapshot_id`, `throughput`, `volume_size`, `volume_type`, `tags` (merged as for `root_block_device`) | No | [] |
| ephemeral_block_devices | list of `device_name` (required), `no_device`, `virtual_name` | No | [] |
| metadata_options | `http_endpoint`, `http_protocol_ipv6`, `http_put_response_hop_limit`, `http_tokens`, `instance_metadata_tags` | No | `http_tokens = "required"` |
| cpu_options | `amd_sev_snp`, `core_count`, `nested_virtualization`, `threads_per_core` | No | absent |
| credit_specification | `cpu_credits` | No | absent |
| enclave_options | `enabled` | No | absent |
| maintenance_options | `auto_recovery` | No | absent |
| private_dns_name_options | `enable_resource_name_dns_a_record`, `enable_resource_name_dns_aaaa_record`, `hostname_type` | No | absent |
| capacity_reservation_specification | `capacity_reservation_preference`, `capacity_reservation_target.{capacity_reservation_id,capacity_reservation_resource_group_arn}` | No | absent |
| instance_market_options | `market_type`, `spot_options.{instance_interruption_behavior,max_price,spot_instance_type,valid_until}` | No | absent |
| instance_launch_template | `id` or `name`, `version` of an existing launch template | No | absent |
| primary_network_interface | `network_interface_id` | No | absent |
| network_interfaces | list of `device_index`, `network_interface_id` (required), `delete_on_termination`, `network_card_index` (deprecated block) | No | [] |
| secondary_network_interfaces | list of `network_card_index`, `secondary_subnet_id` (required), `delete_on_termination`, `device_index`, `interface_type`, `private_ip_address_count` | No | [] |
| timeouts | `create`, `update`, `delete`, `read` | No | absent |

### Security group (`linux_vm.security_group`)

Setting the key (even to `{}`) creates the group in the VM's VPC (`vpc_key`/`vpc_id`), which is then required.

| Key | Type | Required | Default |
| --- | --- | --- | --- |
| name | string | No | `<base>-sg` |
| description | string | No | Managed by Terraform |
| revoke_rules_on_delete | true,false | No | provider default |
| allow_all_egress | true,false; adds an all-protocol 0.0.0.0/0 egress rule | No | false |
| ingress_rules | map of name to rule | No | {} |
| egress_rules | map of name to rule | No | {} |
| tags, timeouts (`create`, `delete`) | map / object | No | n/a |

Rule keys: `ip_protocol` (required), `from_port`, `to_port`, `cidr_ipv4`, `cidr_ipv6`, `prefix_list_id`, `referenced_security_group_id`, `description`, `tags`.

### IAM (`linux_vm.iam_role`)

Setting the key creates the role and an instance profile and attaches the profile to the VM.

| Key | Type | Required | Default |
| --- | --- | --- | --- |
| name, profile_name | string | No | `<base>-role`, `<base>-profile` |
| enable_ssm | true,false; attaches `AmazonSSMManagedInstanceCore` | No | false |
| managed_policy_arns | map of name to policy ARN | No | {} |
| managed_policy_keys | list of keys of the `iam_policy_arns` lookup map; each attaches the policy it maps to (for example one created by `terraform-aws-caf-iam_policy`) | No | [] |
| assume_role_policy | JSON string | No | trusts `ec2.amazonaws.com` |
| description, path, profile_path, max_session_duration, permissions_boundary, force_detach_policies, tags | see provider docs | No | provider default |

### Key pair (`linux_vm.key_pair`)

| Key | Type | Required | Default |
| --- | --- | --- | --- |
| public_key | string | Yes | n/a |
| name, tags | string / map | No | `<base>-key` |

### Data disks (`linux_vm.data_disks`, map of name to disk)

| Key | Type | Required | Default |
| --- | --- | --- | --- |
| device_name | string | Yes | n/a |
| size | GiB | One of `size` or `snapshot_id` | n/a |
| type | string | No | gp3 |
| encrypted | true,false | No | true |
| iops, throughput, kms_key_id, snapshot_id, multi_attach_enabled, final_snapshot, outpost_arn, volume_initialization_rate, availability_zone | see provider docs; `availability_zone` defaults to the instance's | No | provider default |
| force_detach, skip_destroy, stop_instance_before_detaching | attachment options | No | provider default |
| name | string, replaces the Name tag | No | `<base>-ebs-<key>` |
| tags, timeouts (`create`, `update`, `delete`) | map / object | No | n/a |

### Elastic IP (`linux_vm.eip`)

| Key | Type | Required | Default |
| --- | --- | --- | --- |
| allow_reassociation, associate_with_private_ip | association options | No | provider default |
| address, customer_owned_ipv4_pool, ipam_pool_id, network_border_group, public_ipv4_pool | see provider docs | No | provider default |
| name, tags, timeouts (`read`, `update`, `delete`) | string / map / object | No | `<base>-eip` |

### Launch template (`linux_vm.launch_template`)

Setting the key creates a standalone template. The VM uses it only when `attach_to_instance` is true.

| Key | Type | Required | Default |
| --- | --- | --- | --- |
| attach_to_instance | true,false | No | false |
| instance_version | version the VM launches from | No | `$Default` |
| name | string | No | `<base>-lt` |
| description, default_version, update_default_version, image_id, instance_type, kernel_id, ram_disk_id, key_name, ebs_optimized, disable_api_stop, disable_api_termination, instance_initiated_shutdown_behavior, security_group_names, vpc_security_group_ids, user_data, tags | see provider docs | No | provider default |
| metadata_options | as for the instance | No | `http_tokens = "required"` |
| block_device_mappings (list, with `ebs`), capacity_reservation_specification, cpu_options, credit_specification, enclave_options, hibernation_options, iam_instance_profile, instance_market_options, instance_requirements, license_specifications, maintenance_options, monitoring, network_interfaces, network_performance_options, placement, private_dns_name_options, secondary_interfaces, tag_specifications | nested blocks, same names and keys as the provider's `aws_launch_template` | No | absent |

## Image changes

The instance ignores changes to its image (`lifecycle { ignore_changes = [ami] }`). A newer image behind `ami_ssm_parameter`, or a different `ami` in the configuration, shows no change in the plan for an existing VM; only a VM created afterwards uses it. A configuration change of the image is therefore not applied to an existing VM either.

To move a VM to a newer image on purpose, replace it:

1. For an explicit `ami`, set the new ID in `linux_vm.ami`. With `ami_ssm_parameter` nothing needs changing: the lookup already returns the latest image.
2. Apply with the instance named in `-replace`: `terragrunt apply -replace='module.linux_vm["<key>"].aws_instance.this'` from a blueprint, or `tofu apply -replace='aws_instance.this'` when the module is used on its own. Read the plan first: it must show only the instance replaced, plus what depends on its id (Elastic IP association, data disk attachments).

The replacement destroys the old instance and its root volume, so anything kept only on the root disk is lost, and the private IP changes unless `private_ip` is set. Data disks (`linux_vm.data_disks`) are separate volumes that are reattached, but not remounted: mount them from `user_data` or by hand.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.68 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | 6.68.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_ebs_volume.data](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ebs_volume) | resource |
| [aws_eip.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eip) | resource |
| [aws_eip_association.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eip_association) | resource |
| [aws_iam_instance_profile.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_instance_profile) | resource |
| [aws_iam_role.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy_attachment.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_instance.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/instance) | resource |
| [aws_key_pair.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/key_pair) | resource |
| [aws_launch_template.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/launch_template) | resource |
| [aws_security_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_volume_attachment.data](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/volume_attachment) | resource |
| [aws_vpc_security_group_egress_rule.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |
| [aws_default_tags.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/default_tags) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |
| [aws_ssm_parameter.ami](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ssm_parameter) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_env"></a> [env](#input\_env) | (Required) env value used in name generation | `string` | n/a | yes |
| <a name="input_iam_policy_arns"></a> [iam\_policy\_arns](#input\_iam\_policy\_arns) | Optional map of policy key to its ARN. Resolves linux\_vm.iam\_role.managed\_policy\_keys. e.g. { for k, v in module.iam\_policy : k => v.arn } | `map(string)` | `{}` | no |
| <a name="input_linux_vm"></a> [linux\_vm](#input\_linux\_vm) | (Required) Object describing the Linux VM (see TFVars Parameters in the README). Optional `name` key overrides the auto-derived name. | `any` | `{}` | no |
| <a name="input_subnet_ids"></a> [subnet\_ids](#input\_subnet\_ids) | Optional map of VPC key to a map of subnet key to its ID. Resolves linux\_vm.subnet\_key within the VM's VPC. e.g. { for k, v in module.vpc : k => v.subnet\_ids } | `map(map(string))` | `{}` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to all resources (merged with linux\_vm.tags) | `map(string)` | `{}` | no |
| <a name="input_userDefinedString"></a> [userDefinedString](#input\_userDefinedString) | (Required) UserDefinedString part of the name of the Linux VM | `string` | n/a | yes |
| <a name="input_user_data"></a> [user\_data](#input\_user\_data) | Plain-text user data (cloud-init or shell script) for the VM. Mutually exclusive with linux\_vm.user\_data\_base64. | `string` | `null` | no |
| <a name="input_vpc_ids"></a> [vpc\_ids](#input\_vpc\_ids) | Optional map of VPC key to its ID. Resolves linux\_vm.vpc\_key. e.g. { for k, v in module.vpc : k => v.id } | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_arn"></a> [arn](#output\_arn) | Returns the ARN of the instance |
| <a name="output_availability_zone"></a> [availability\_zone](#output\_availability\_zone) | Availability zone the instance runs in |
| <a name="output_data_volume_ids"></a> [data\_volume\_ids](#output\_data\_volume\_ids) | Map of data\_disks key to EBS volume ID |
| <a name="output_iam_instance_profile_name"></a> [iam\_instance\_profile\_name](#output\_iam\_instance\_profile\_name) | Name of the instance profile attached to the instance (null when none) |
| <a name="output_iam_role_arn"></a> [iam\_role\_arn](#output\_iam\_role\_arn) | ARN of the IAM role created by linux\_vm.iam\_role (null when not created) |
| <a name="output_iam_role_name"></a> [iam\_role\_name](#output\_iam\_role\_name) | Name of the IAM role created by linux\_vm.iam\_role (null when not created) |
| <a name="output_id"></a> [id](#output\_id) | Returns the ID of the instance |
| <a name="output_key_pair_name"></a> [key\_pair\_name](#output\_key\_pair\_name) | Name of the key pair attached to the instance (null when none) |
| <a name="output_launch_template_id"></a> [launch\_template\_id](#output\_launch\_template\_id) | ID of the launch template created by linux\_vm.launch\_template (null when not created) |
| <a name="output_name"></a> [name](#output\_name) | Returns the Name tag of the instance |
| <a name="output_object"></a> [object](#output\_object) | Returns the full aws\_instance resource object |
| <a name="output_primary_network_interface_id"></a> [primary\_network\_interface\_id](#output\_primary\_network\_interface\_id) | ID of the primary network interface |
| <a name="output_private_ip"></a> [private\_ip](#output\_private\_ip) | Private IPv4 address of the instance |
| <a name="output_public_ip"></a> [public\_ip](#output\_public\_ip) | Elastic IP when linux\_vm.eip is set, otherwise the instance's auto-assigned public IP (null when none) |
| <a name="output_security_group_id"></a> [security\_group\_id](#output\_security\_group\_id) | ID of the security group created by linux\_vm.security\_group (null when not created) |
<!-- END_TF_DOCS -->
