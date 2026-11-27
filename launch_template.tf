## Standalone launch template for Auto Scaling / fleet use. The VM itself only uses it when
## linux_vm.launch_template.attach_to_instance = true (or linux_vm.instance_launch_template is set).
locals {
  lt = try(var.linux_vm.launch_template, {})
}

resource "aws_launch_template" "this" {
  for_each = try(var.linux_vm.launch_template, null) != null ? { enabled = true } : {}

  name                                 = local.lt-name
  description                          = try(local.lt.description, null)
  default_version                      = try(local.lt.default_version, null)
  update_default_version               = try(local.lt.update_default_version, null)
  image_id                             = try(local.lt.image_id, null)
  instance_type                        = try(local.lt.instance_type, null)
  kernel_id                            = try(local.lt.kernel_id, null)
  ram_disk_id                          = try(local.lt.ram_disk_id, null)
  key_name                             = try(local.lt.key_name, null)
  ebs_optimized                        = try(local.lt.ebs_optimized, null)
  disable_api_stop                     = try(local.lt.disable_api_stop, null)
  disable_api_termination              = try(local.lt.disable_api_termination, null)
  instance_initiated_shutdown_behavior = try(local.lt.instance_initiated_shutdown_behavior, null)
  security_group_names                 = try(local.lt.security_group_names, null)
  vpc_security_group_ids               = try(local.lt.vpc_security_group_ids, null)
  user_data                            = try(local.lt.user_data, null)

  # Tags - Merging tags provided by ESLZ with tags provided by the user
  tags = merge(var.tags, try(local.lt.tags, {}), local.module_tag, { Name = local.lt-name })

  # IMDSv2 is required unless the caller says otherwise.
  metadata_options {
    http_endpoint               = try(local.lt.metadata_options.http_endpoint, null)
    http_protocol_ipv6          = try(local.lt.metadata_options.http_protocol_ipv6, null)
    http_put_response_hop_limit = try(local.lt.metadata_options.http_put_response_hop_limit, null)
    http_tokens                 = try(local.lt.metadata_options.http_tokens, "required")
    instance_metadata_tags      = try(local.lt.metadata_options.instance_metadata_tags, null)
  }

  dynamic "block_device_mappings" {
    for_each = try(local.lt.block_device_mappings, [])
    content {
      device_name  = try(block_device_mappings.value.device_name, null)
      no_device    = try(block_device_mappings.value.no_device, null)
      virtual_name = try(block_device_mappings.value.virtual_name, null)

      dynamic "ebs" {
        for_each = try(block_device_mappings.value.ebs, null) != null ? [block_device_mappings.value.ebs] : []
        content {
          delete_on_termination      = try(ebs.value.delete_on_termination, null)
          encrypted                  = try(ebs.value.encrypted, "true")
          iops                       = try(ebs.value.iops, null)
          kms_key_id                 = try(ebs.value.kms_key_id, null)
          snapshot_id                = try(ebs.value.snapshot_id, null)
          throughput                 = try(ebs.value.throughput, null)
          volume_initialization_rate = try(ebs.value.volume_initialization_rate, null)
          volume_size                = try(ebs.value.volume_size, null)
          volume_type                = try(ebs.value.volume_type, null)
        }
      }
    }
  }

  dynamic "capacity_reservation_specification" {
    for_each = try(local.lt.capacity_reservation_specification, null) != null ? [local.lt.capacity_reservation_specification] : []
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
    for_each = try(local.lt.cpu_options, null) != null ? [local.lt.cpu_options] : []
    content {
      amd_sev_snp           = try(cpu_options.value.amd_sev_snp, null)
      core_count            = try(cpu_options.value.core_count, null)
      nested_virtualization = try(cpu_options.value.nested_virtualization, null)
      threads_per_core      = try(cpu_options.value.threads_per_core, null)
    }
  }

  dynamic "credit_specification" {
    for_each = try(local.lt.credit_specification, null) != null ? [local.lt.credit_specification] : []
    content {
      cpu_credits = try(credit_specification.value.cpu_credits, null)
    }
  }

  dynamic "enclave_options" {
    for_each = try(local.lt.enclave_options, null) != null ? [local.lt.enclave_options] : []
    content {
      enabled = try(enclave_options.value.enabled, null)
    }
  }

  dynamic "hibernation_options" {
    for_each = try(local.lt.hibernation_options, null) != null ? [local.lt.hibernation_options] : []
    content {
      configured = hibernation_options.value.configured
    }
  }

  dynamic "iam_instance_profile" {
    for_each = try(local.lt.iam_instance_profile, null) != null ? [local.lt.iam_instance_profile] : []
    content {
      arn  = try(iam_instance_profile.value.arn, null)
      name = try(iam_instance_profile.value.name, null)
    }
  }

  dynamic "instance_market_options" {
    for_each = try(local.lt.instance_market_options, null) != null ? [local.lt.instance_market_options] : []
    content {
      market_type = try(instance_market_options.value.market_type, null)

      dynamic "spot_options" {
        for_each = try(instance_market_options.value.spot_options, null) != null ? [instance_market_options.value.spot_options] : []
        content {
          block_duration_minutes         = try(spot_options.value.block_duration_minutes, null)
          instance_interruption_behavior = try(spot_options.value.instance_interruption_behavior, null)
          max_price                      = try(spot_options.value.max_price, null)
          spot_instance_type             = try(spot_options.value.spot_instance_type, null)
          valid_until                    = try(spot_options.value.valid_until, null)
        }
      }
    }
  }

  dynamic "instance_requirements" {
    for_each = try(local.lt.instance_requirements, null) != null ? [local.lt.instance_requirements] : []
    iterator = ir
    content {
      accelerator_manufacturers                               = try(ir.value.accelerator_manufacturers, null)
      accelerator_names                                       = try(ir.value.accelerator_names, null)
      accelerator_types                                       = try(ir.value.accelerator_types, null)
      allowed_instance_types                                  = try(ir.value.allowed_instance_types, null)
      bare_metal                                              = try(ir.value.bare_metal, null)
      burstable_performance                                   = try(ir.value.burstable_performance, null)
      cpu_manufacturers                                       = try(ir.value.cpu_manufacturers, null)
      excluded_instance_types                                 = try(ir.value.excluded_instance_types, null)
      instance_generations                                    = try(ir.value.instance_generations, null)
      local_storage                                           = try(ir.value.local_storage, null)
      local_storage_types                                     = try(ir.value.local_storage_types, null)
      max_spot_price_as_percentage_of_optimal_on_demand_price = try(ir.value.max_spot_price_as_percentage_of_optimal_on_demand_price, null)
      on_demand_max_price_percentage_over_lowest_price        = try(ir.value.on_demand_max_price_percentage_over_lowest_price, null)
      require_hibernate_support                               = try(ir.value.require_hibernate_support, null)
      spot_max_price_percentage_over_lowest_price             = try(ir.value.spot_max_price_percentage_over_lowest_price, null)

      memory_mib {
        min = ir.value.memory_mib.min
        max = try(ir.value.memory_mib.max, null)
      }

      vcpu_count {
        min = ir.value.vcpu_count.min
        max = try(ir.value.vcpu_count.max, null)
      }

      dynamic "accelerator_count" {
        for_each = try(ir.value.accelerator_count, null) != null ? [ir.value.accelerator_count] : []
        content {
          min = try(accelerator_count.value.min, null)
          max = try(accelerator_count.value.max, null)
        }
      }

      dynamic "accelerator_total_memory_mib" {
        for_each = try(ir.value.accelerator_total_memory_mib, null) != null ? [ir.value.accelerator_total_memory_mib] : []
        content {
          min = try(accelerator_total_memory_mib.value.min, null)
          max = try(accelerator_total_memory_mib.value.max, null)
        }
      }

      dynamic "baseline_ebs_bandwidth_mbps" {
        for_each = try(ir.value.baseline_ebs_bandwidth_mbps, null) != null ? [ir.value.baseline_ebs_bandwidth_mbps] : []
        content {
          min = try(baseline_ebs_bandwidth_mbps.value.min, null)
          max = try(baseline_ebs_bandwidth_mbps.value.max, null)
        }
      }

      dynamic "memory_gib_per_vcpu" {
        for_each = try(ir.value.memory_gib_per_vcpu, null) != null ? [ir.value.memory_gib_per_vcpu] : []
        content {
          min = try(memory_gib_per_vcpu.value.min, null)
          max = try(memory_gib_per_vcpu.value.max, null)
        }
      }

      dynamic "network_bandwidth_gbps" {
        for_each = try(ir.value.network_bandwidth_gbps, null) != null ? [ir.value.network_bandwidth_gbps] : []
        content {
          min = try(network_bandwidth_gbps.value.min, null)
          max = try(network_bandwidth_gbps.value.max, null)
        }
      }

      dynamic "network_interface_count" {
        for_each = try(ir.value.network_interface_count, null) != null ? [ir.value.network_interface_count] : []
        content {
          min = try(network_interface_count.value.min, null)
          max = try(network_interface_count.value.max, null)
        }
      }

      dynamic "total_local_storage_gb" {
        for_each = try(ir.value.total_local_storage_gb, null) != null ? [ir.value.total_local_storage_gb] : []
        content {
          min = try(total_local_storage_gb.value.min, null)
          max = try(total_local_storage_gb.value.max, null)
        }
      }
    }
  }

  dynamic "license_specification" {
    for_each = try(local.lt.license_specifications, [])
    content {
      license_configuration_arn = license_specification.value.license_configuration_arn
    }
  }

  dynamic "maintenance_options" {
    for_each = try(local.lt.maintenance_options, null) != null ? [local.lt.maintenance_options] : []
    content {
      auto_recovery = try(maintenance_options.value.auto_recovery, null)
    }
  }

  dynamic "monitoring" {
    for_each = try(local.lt.monitoring, null) != null ? [local.lt.monitoring] : []
    content {
      enabled = try(monitoring.value.enabled, null)
    }
  }

  dynamic "network_interfaces" {
    for_each = try(local.lt.network_interfaces, [])
    content {
      associate_carrier_ip_address = try(network_interfaces.value.associate_carrier_ip_address, null)
      associate_public_ip_address  = try(network_interfaces.value.associate_public_ip_address, null)
      delete_on_termination        = try(network_interfaces.value.delete_on_termination, null)
      description                  = try(network_interfaces.value.description, null)
      device_index                 = try(network_interfaces.value.device_index, null)
      ena_queue_count              = try(network_interfaces.value.ena_queue_count, null)
      interface_type               = try(network_interfaces.value.interface_type, null)
      ipv4_address_count           = try(network_interfaces.value.ipv4_address_count, null)
      ipv4_addresses               = try(network_interfaces.value.ipv4_addresses, null)
      ipv4_prefix_count            = try(network_interfaces.value.ipv4_prefix_count, null)
      ipv4_prefixes                = try(network_interfaces.value.ipv4_prefixes, null)
      ipv6_address_count           = try(network_interfaces.value.ipv6_address_count, null)
      ipv6_addresses               = try(network_interfaces.value.ipv6_addresses, null)
      ipv6_prefix_count            = try(network_interfaces.value.ipv6_prefix_count, null)
      ipv6_prefixes                = try(network_interfaces.value.ipv6_prefixes, null)
      network_card_index           = try(network_interfaces.value.network_card_index, null)
      network_interface_id         = try(network_interfaces.value.network_interface_id, null)
      primary_ipv6                 = try(network_interfaces.value.primary_ipv6, null)
      private_ip_address           = try(network_interfaces.value.private_ip_address, null)
      security_groups              = try(network_interfaces.value.security_groups, null)
      subnet_id                    = try(network_interfaces.value.subnet_id, null)

      dynamic "connection_tracking_specification" {
        for_each = try(network_interfaces.value.connection_tracking_specification, null) != null ? [network_interfaces.value.connection_tracking_specification] : []
        content {
          tcp_established_timeout = try(connection_tracking_specification.value.tcp_established_timeout, null)
          udp_stream_timeout      = try(connection_tracking_specification.value.udp_stream_timeout, null)
          udp_timeout             = try(connection_tracking_specification.value.udp_timeout, null)
        }
      }

      dynamic "ena_srd_specification" {
        for_each = try(network_interfaces.value.ena_srd_specification, null) != null ? [network_interfaces.value.ena_srd_specification] : []
        content {
          ena_srd_enabled = try(ena_srd_specification.value.ena_srd_enabled, null)

          dynamic "ena_srd_udp_specification" {
            for_each = try(ena_srd_specification.value.ena_srd_udp_specification, null) != null ? [ena_srd_specification.value.ena_srd_udp_specification] : []
            content {
              ena_srd_udp_enabled = try(ena_srd_udp_specification.value.ena_srd_udp_enabled, null)
            }
          }
        }
      }
    }
  }

  dynamic "network_performance_options" {
    for_each = try(local.lt.network_performance_options, null) != null ? [local.lt.network_performance_options] : []
    content {
      bandwidth_weighting = try(network_performance_options.value.bandwidth_weighting, null)
    }
  }

  dynamic "placement" {
    for_each = try(local.lt.placement, null) != null ? [local.lt.placement] : []
    content {
      affinity                = try(placement.value.affinity, null)
      availability_zone       = try(placement.value.availability_zone, null)
      group_id                = try(placement.value.group_id, null)
      group_name              = try(placement.value.group_name, null)
      host_id                 = try(placement.value.host_id, null)
      host_resource_group_arn = try(placement.value.host_resource_group_arn, null)
      partition_number        = try(placement.value.partition_number, null)
      spread_domain           = try(placement.value.spread_domain, null)
      tenancy                 = try(placement.value.tenancy, null)
    }
  }

  dynamic "private_dns_name_options" {
    for_each = try(local.lt.private_dns_name_options, null) != null ? [local.lt.private_dns_name_options] : []
    content {
      enable_resource_name_dns_a_record    = try(private_dns_name_options.value.enable_resource_name_dns_a_record, null)
      enable_resource_name_dns_aaaa_record = try(private_dns_name_options.value.enable_resource_name_dns_aaaa_record, null)
      hostname_type                        = try(private_dns_name_options.value.hostname_type, null)
    }
  }

  dynamic "secondary_interfaces" {
    for_each = try(local.lt.secondary_interfaces, [])
    content {
      delete_on_termination    = try(secondary_interfaces.value.delete_on_termination, null)
      device_index             = try(secondary_interfaces.value.device_index, null)
      interface_type           = try(secondary_interfaces.value.interface_type, null)
      network_card_index       = try(secondary_interfaces.value.network_card_index, null)
      private_ip_address_count = try(secondary_interfaces.value.private_ip_address_count, null)
      private_ip_addresses     = try(secondary_interfaces.value.private_ip_addresses, null)
      secondary_subnet_id      = try(secondary_interfaces.value.secondary_subnet_id, null)
    }
  }

  dynamic "tag_specifications" {
    for_each = try(local.lt.tag_specifications, [])
    content {
      resource_type = try(tag_specifications.value.resource_type, null)
      tags          = merge(var.tags, try(tag_specifications.value.tags, {}), local.module_tag)
    }
  }
}
