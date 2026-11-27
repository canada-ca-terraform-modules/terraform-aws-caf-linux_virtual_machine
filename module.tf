## The core, always-created resource: the EC2 instance. Supporting resources live in
## ami.tf, security_group.tf, iam.tf, key_pair.tf, storage.tf, eip.tf and launch_template.tf.
locals {
  ami = try(var.linux_vm.ami, null) != null ? var.linux_vm.ami : try(data.aws_ssm_parameter.ami["enabled"].insecure_value, null)

  # An explicit instance_launch_template wins; otherwise attach the module-created template on request.
  launch-template-explicit = try(var.linux_vm.instance_launch_template, null)
  launch-template-attach   = try(var.linux_vm.launch_template.attach_to_instance, false)
  has-launch-template      = local.launch-template-explicit != null || local.launch-template-attach

  vpc-security-group-ids = concat(
    [for sg in aws_security_group.this : sg.id],
    tolist(try(var.linux_vm.vpc_security_group_ids, []))
  )

  instance-profile = try(aws_iam_instance_profile.this["enabled"].name, try(var.linux_vm.iam_instance_profile, null))
  key-name         = try(aws_key_pair.this["enabled"].key_name, try(var.linux_vm.key_name, null))

  # A literal vpc_id/subnet_id wins; otherwise vpc_key and subnet_key resolve through vpc_ids/subnet_ids.
  vpc-key   = try(var.linux_vm.vpc_key, null)
  vpc-id    = try(var.linux_vm.vpc_id, var.vpc_ids[local.vpc-key], null)
  subnet-id = try(var.linux_vm.subnet_id, var.subnet_ids[local.vpc-key][var.linux_vm.subnet_key], null)
}

resource "aws_instance" "this" {
  ami           = local.ami
  instance_type = try(var.linux_vm.instance_type, local.has-launch-template ? null : "t3.micro")

  # Networking
  subnet_id                   = local.subnet-id
  availability_zone           = try(var.linux_vm.availability_zone, null)
  private_ip                  = try(var.linux_vm.private_ip, null)
  secondary_private_ips       = try(var.linux_vm.secondary_private_ips, null)
  ipv6_address_count          = try(var.linux_vm.ipv6_address_count, null)
  ipv6_addresses              = try(var.linux_vm.ipv6_addresses, null)
  enable_primary_ipv6         = try(var.linux_vm.enable_primary_ipv6, null)
  associate_public_ip_address = try(var.linux_vm.associate_public_ip_address, false)
  source_dest_check           = try(var.linux_vm.source_dest_check, null)
  vpc_security_group_ids      = length(local.vpc-security-group-ids) > 0 ? local.vpc-security-group-ids : null

  # Identity and access
  iam_instance_profile = local.instance-profile
  key_name             = local.key-name

  # Placement
  tenancy                    = try(var.linux_vm.tenancy, null)
  host_id                    = try(var.linux_vm.host_id, null)
  host_resource_group_arn    = try(var.linux_vm.host_resource_group_arn, null)
  placement_group            = try(var.linux_vm.placement_group, null)
  placement_group_id         = try(var.linux_vm.placement_group_id, null)
  placement_partition_number = try(var.linux_vm.placement_partition_number, null)

  # Behaviour
  monitoring                           = try(var.linux_vm.monitoring, null)
  ebs_optimized                        = try(var.linux_vm.ebs_optimized, null)
  disable_api_termination              = try(var.linux_vm.disable_api_termination, null)
  disable_api_stop                     = try(var.linux_vm.disable_api_stop, null)
  instance_initiated_shutdown_behavior = try(var.linux_vm.instance_initiated_shutdown_behavior, null)
  hibernation                          = try(var.linux_vm.hibernation, null)
  get_password_data                    = try(var.linux_vm.get_password_data, null)
  force_destroy                        = try(var.linux_vm.force_destroy, null)

  user_data                   = var.user_data
  user_data_base64            = try(var.linux_vm.user_data_base64, null)
  user_data_replace_on_change = try(var.linux_vm.user_data_replace_on_change, null)

  # Tags - Merging tags provided by ESLZ with tags provided by the user. Name is last so the naming standard wins.
  tags        = merge(var.tags, try(var.linux_vm.tags, {}), local.module_tag, { Name = local.vm-name })
  volume_tags = local.volume_tags

  root_block_device {
    delete_on_termination = try(var.linux_vm.root_block_device.delete_on_termination, null)
    encrypted             = try(var.linux_vm.root_block_device.encrypted, true)
    iops                  = try(var.linux_vm.root_block_device.iops, null)
    kms_key_id            = try(var.linux_vm.root_block_device.kms_key_id, null)
    throughput            = try(var.linux_vm.root_block_device.throughput, null)
    volume_size           = try(var.linux_vm.root_block_device.volume_size, null)
    volume_type           = try(var.linux_vm.root_block_device.volume_type, "gp3")
    tags                  = local.volume_tags == null ? merge(local.volume_base_tags, try(var.linux_vm.root_block_device.tags, {})) : null
  }

  # IMDSv2 is required unless the caller says otherwise.
  metadata_options {
    http_endpoint               = try(var.linux_vm.metadata_options.http_endpoint, null)
    http_protocol_ipv6          = try(var.linux_vm.metadata_options.http_protocol_ipv6, null)
    http_put_response_hop_limit = try(var.linux_vm.metadata_options.http_put_response_hop_limit, null)
    http_tokens                 = try(var.linux_vm.metadata_options.http_tokens, "required")
    instance_metadata_tags      = try(var.linux_vm.metadata_options.instance_metadata_tags, null)
  }

  dynamic "ebs_block_device" {
    for_each = try(var.linux_vm.ebs_block_devices, [])
    content {
      device_name           = ebs_block_device.value.device_name
      delete_on_termination = try(ebs_block_device.value.delete_on_termination, null)
      encrypted             = try(ebs_block_device.value.encrypted, true)
      iops                  = try(ebs_block_device.value.iops, null)
      kms_key_id            = try(ebs_block_device.value.kms_key_id, null)
      snapshot_id           = try(ebs_block_device.value.snapshot_id, null)
      throughput            = try(ebs_block_device.value.throughput, null)
      volume_size           = try(ebs_block_device.value.volume_size, null)
      volume_type           = try(ebs_block_device.value.volume_type, null)
      tags                  = local.volume_tags == null ? merge(local.volume_base_tags, try(ebs_block_device.value.tags, {})) : null
    }
  }

  dynamic "ephemeral_block_device" {
    for_each = try(var.linux_vm.ephemeral_block_devices, [])
    content {
      device_name  = ephemeral_block_device.value.device_name
      no_device    = try(ephemeral_block_device.value.no_device, null)
      virtual_name = try(ephemeral_block_device.value.virtual_name, null)
    }
  }

  dynamic "capacity_reservation_specification" {
    for_each = try(var.linux_vm.capacity_reservation_specification, null) != null ? [var.linux_vm.capacity_reservation_specification] : []
    content {
      capacity_reservation_preference = try(capacity_reservation_specification.value.capacity_reservation_preference, null)

      dynamic "capacity_reservation_target" {
        for_each = try(capacity_reservation_specification.value.capacity_reservation_target, null) != null ? [capacity_reservation_specification.value.capacity_reservation_target] : []
        content {
          capacity_reservation_id                 = try(capacity_reservation_target.value.capacity_reservation_id, null)
          capacity_reservation_resource_group_arn = try(capacity_reservation_target.value.capacity_reservation_resource_group_arn, null)
        }
      }
    }
  }

  dynamic "cpu_options" {
    for_each = try(var.linux_vm.cpu_options, null) != null ? [var.linux_vm.cpu_options] : []
    content {
      amd_sev_snp           = try(cpu_options.value.amd_sev_snp, null)
      core_count            = try(cpu_options.value.core_count, null)
      nested_virtualization = try(cpu_options.value.nested_virtualization, null)
      threads_per_core      = try(cpu_options.value.threads_per_core, null)
    }
  }

  dynamic "credit_specification" {
    for_each = try(var.linux_vm.credit_specification, null) != null ? [var.linux_vm.credit_specification] : []
    content {
      cpu_credits = try(credit_specification.value.cpu_credits, null)
    }
  }

  dynamic "enclave_options" {
    for_each = try(var.linux_vm.enclave_options, null) != null ? [var.linux_vm.enclave_options] : []
    content {
      enabled = try(enclave_options.value.enabled, null)
    }
  }

  dynamic "instance_market_options" {
    for_each = try(var.linux_vm.instance_market_options, null) != null ? [var.linux_vm.instance_market_options] : []
    content {
      market_type = try(instance_market_options.value.market_type, null)

      dynamic "spot_options" {
        for_each = try(instance_market_options.value.spot_options, null) != null ? [instance_market_options.value.spot_options] : []
        content {
          instance_interruption_behavior = try(spot_options.value.instance_interruption_behavior, null)
          max_price                      = try(spot_options.value.max_price, null)
          spot_instance_type             = try(spot_options.value.spot_instance_type, null)
          valid_until                    = try(spot_options.value.valid_until, null)
        }
      }
    }
  }

  dynamic "launch_template" {
    for_each = local.has-launch-template ? [1] : []
    content {
      id      = local.launch-template-explicit != null ? try(local.launch-template-explicit.id, null) : aws_launch_template.this["enabled"].id
      name    = local.launch-template-explicit != null ? try(local.launch-template-explicit.name, null) : null
      version = local.launch-template-explicit != null ? try(local.launch-template-explicit.version, null) : try(var.linux_vm.launch_template.instance_version, "$Default")
    }
  }

  dynamic "maintenance_options" {
    for_each = try(var.linux_vm.maintenance_options, null) != null ? [var.linux_vm.maintenance_options] : []
    content {
      auto_recovery = try(maintenance_options.value.auto_recovery, null)
    }
  }

  dynamic "network_interface" {
    for_each = try(var.linux_vm.network_interfaces, [])
    content {
      device_index          = network_interface.value.device_index
      network_interface_id  = network_interface.value.network_interface_id
      delete_on_termination = try(network_interface.value.delete_on_termination, null)
      network_card_index    = try(network_interface.value.network_card_index, null)
    }
  }

  dynamic "primary_network_interface" {
    for_each = try(var.linux_vm.primary_network_interface, null) != null ? [var.linux_vm.primary_network_interface] : []
    content {
      network_interface_id = primary_network_interface.value.network_interface_id
    }
  }

  dynamic "private_dns_name_options" {
    for_each = try(var.linux_vm.private_dns_name_options, null) != null ? [var.linux_vm.private_dns_name_options] : []
    content {
      enable_resource_name_dns_a_record    = try(private_dns_name_options.value.enable_resource_name_dns_a_record, null)
      enable_resource_name_dns_aaaa_record = try(private_dns_name_options.value.enable_resource_name_dns_aaaa_record, null)
      hostname_type                        = try(private_dns_name_options.value.hostname_type, null)
    }
  }

  dynamic "secondary_network_interface" {
    for_each = try(var.linux_vm.secondary_network_interfaces, [])
    content {
      network_card_index       = secondary_network_interface.value.network_card_index
      secondary_subnet_id      = secondary_network_interface.value.secondary_subnet_id
      delete_on_termination    = try(secondary_network_interface.value.delete_on_termination, null)
      device_index             = try(secondary_network_interface.value.device_index, null)
      interface_type           = try(secondary_network_interface.value.interface_type, null)
      private_ip_address_count = try(secondary_network_interface.value.private_ip_address_count, null)
    }
  }

  dynamic "timeouts" {
    for_each = try(var.linux_vm.timeouts, null) != null ? [var.linux_vm.timeouts] : []
    content {
      create = try(timeouts.value.create, null)
      update = try(timeouts.value.update, null)
      delete = try(timeouts.value.delete, null)
      read   = try(timeouts.value.read, null)
    }
  }

  lifecycle {
    # The image is only read at creation: a newer image behind the SSM parameter, or a changed
    # linux_vm.ami, must not replace a running instance.
    ignore_changes = [ami]

    precondition {
      condition     = try(var.linux_vm.volume_tags, null) == null || (try(var.linux_vm.root_block_device.tags, null) == null && alltrue([for device in try(var.linux_vm.ebs_block_devices, []) : try(device.tags, null) == null]))
      error_message = "volume_tags owns the tags of every volume: it cannot be set together with root_block_device.tags or the tags of an ebs_block_devices entry."
    }

    precondition {
      condition = try(var.linux_vm.subnet_key, null) == null || try(var.linux_vm.subnet_id, null) != null || (
        local.vpc-key != null && contains(keys(try(var.subnet_ids[local.vpc-key], {})), var.linux_vm.subnet_key)
      )
      error_message = "linux_vm.subnet_key needs linux_vm.vpc_key, and the subnet_key must exist under that VPC in subnet_ids."
    }
    precondition {
      condition     = local.ami != null || local.has-launch-template
      error_message = "Set linux_vm.ami, linux_vm.ami_ssm_parameter, or a launch template that supplies the image."
    }
    precondition {
      condition     = var.user_data == null || try(var.linux_vm.user_data_base64, null) == null
      error_message = "user_data and linux_vm.user_data_base64 are mutually exclusive."
    }
  }
}

# The provider tags an instance's volumes with its default tags only at creation; this data source lets each volume carry them,
# so a later change of the default tags reaches the volumes in place.
data "aws_default_tags" "this" {}
