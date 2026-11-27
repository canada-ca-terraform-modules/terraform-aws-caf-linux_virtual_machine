## One example instance per key; the key becomes userDefinedString (name: <env>-<key>-ec2).
## Group headings match the module's .tf files. Every optional key is listed commented out.

linux_vms = {
  example01 = {
    # Pick ONE of vpc_key + subnet_key (keys of vpc_ids / that VPC's subnet_ids) or literal vpc_id + subnet_id.
    vpc_key    = "client1"
    subnet_key = "app-1a"
    # vpc_id    = "vpc-0123456789abcdef0"
    # subnet_id = "subnet-0123456789abcdef0"

    # Pick ONE of ami (pinned) or ami_ssm_parameter (the latest image). Either is read only when the
    # instance is created; to move an existing VM to a newer image, see the README, Image changes.
    ami_ssm_parameter = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
    # ami = "ami-0123456789abcdef0"

    instance_type = "t3.small"
    # user_data_file = "scripts/cloud-init.yaml" # read relative to the terragrunt working dir

    root_block_device = { volume_size = 30 } # encrypted gp3 by default

    # --- iam.tf ---
    iam_role = {
      enable_ssm = true # attaches AmazonSSMManagedInstanceCore (Session Manager)
      # managed_policy_arns  = { cw = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy" }
      # assume_role_policy   = "<json>"  # default trusts ec2.amazonaws.com
      # description          = "text"
      # path                 = "/"
      # permissions_boundary = "arn:aws:iam::123456789012:policy/boundary"
      # max_session_duration = 3600
      # force_detach_policies = true
      # profile_name / profile_path / name / tags
    }
    # iam_instance_profile = "existing-profile" # use instead of iam_role to reuse a profile

    # --- security_group.tf ---
    security_group = {
      # allow_all_egress = true # off by default: no implicit outbound rule
      ingress_rules = {
        # ssh = { ip_protocol = "tcp", from_port = 22, to_port = 22, cidr_ipv4 = "10.0.0.0/8", description = "SSH from corp" }
      }
      egress_rules = {
        https = { ip_protocol = "tcp", from_port = 443, to_port = 443, cidr_ipv4 = "0.0.0.0/0", description = "HTTPS (SSM, package repos)" }
      }
      # also: description, revoke_rules_on_delete, name, tags, timeouts; rule keys cidr_ipv6, prefix_list_id, referenced_security_group_id, tags
    }
    # vpc_security_group_ids = ["sg-0123456789abcdef0"] # existing groups, merged with the one above

    # --- storage.tf ---
    # data_disks = {
    #   data = { device_name = "/dev/sdf", size = 100 } # encrypted gp3 by default
    #   # also: type, iops, throughput, encrypted, kms_key_id, snapshot_id, multi_attach_enabled, final_snapshot,
    #   # outpost_arn, volume_initialization_rate, availability_zone, name, tags, timeouts,
    #   # force_detach, skip_destroy, stop_instance_before_detaching
    # }
    # ebs_block_devices = [{ device_name = "/dev/sdh", volume_size = 5 }] # inline alternative, tied to the instance lifecycle
    # ephemeral_block_devices = [{ device_name = "/dev/sdi", virtual_name = "ephemeral0" }]

    # --- key_pair.tf ---
    # key_pair = { public_key = "ssh-ed25519 AAAA..." } # name, tags
    # key_name = "existing-key"                         # use instead of key_pair to reuse a key

    # --- eip.tf ---
    # eip = { allow_reassociation = true } # also: address, associate_with_private_ip, public_ipv4_pool, customer_owned_ipv4_pool, ipam_pool_id, network_border_group, name, tags, timeouts

    # --- launch_template.tf ---
    # launch_template = {
    #   image_id = "ami-0123456789abcdef0"
    #   instance_type = "t3.small"
    #   attach_to_instance = false  # true: the VM itself launches from this template
    #   instance_version = "$Default"
    #   # name, description, default_version, update_default_version, kernel_id, ram_disk_id, key_name, ebs_optimized,
    #   # disable_api_stop, disable_api_termination, instance_initiated_shutdown_behavior, security_group_names,
    #   # vpc_security_group_ids, user_data, tags, block_device_mappings, capacity_reservation_specification,
    #   # cpu_options, credit_specification, enclave_options, hibernation_options, iam_instance_profile,
    #   # instance_market_options, instance_requirements, license_specifications, maintenance_options,
    #   # metadata_options, monitoring, network_interfaces, network_performance_options, placement,
    #   # private_dns_name_options, secondary_interfaces, tag_specifications
    # }
    # instance_launch_template = { id = "lt-0123456789abcdef0", version = "$Default" } # use an existing template

    # --- module.tf: instance ---
    # associate_public_ip_address = true # default false
    # availability_zone / private_ip / secondary_private_ips / ipv6_address_count / ipv6_addresses / enable_primary_ipv6
    # source_dest_check = false
    # monitoring = true
    # ebs_optimized = true
    # disable_api_termination = true
    # disable_api_stop = true
    # instance_initiated_shutdown_behavior = "stop"
    # hibernation = true
    # tenancy / host_id / host_resource_group_arn / placement_group / placement_group_id / placement_partition_number
    # get_password_data / force_destroy / user_data_base64 / user_data_replace_on_change / volume_tags / tags / name
    # metadata_options = { http_tokens = "required", http_put_response_hop_limit = 1, http_endpoint = "enabled", http_protocol_ipv6 = "disabled", instance_metadata_tags = "disabled" }
    # cpu_options = { core_count = 1, threads_per_core = 1 } # also amd_sev_snp, nested_virtualization
    # credit_specification = { cpu_credits = "unlimited" }
    # maintenance_options = { auto_recovery = "default" }
    # enclave_options = { enabled = true }
    # private_dns_name_options = { hostname_type = "resource-name", enable_resource_name_dns_a_record = true, enable_resource_name_dns_aaaa_record = false }
    # capacity_reservation_specification = { capacity_reservation_preference = "open", capacity_reservation_target = { capacity_reservation_id = "cr-123" } }
    # instance_market_options = { market_type = "spot", spot_options = { max_price = "0.05", spot_instance_type = "one-time", instance_interruption_behavior = "terminate", valid_until = "2027-01-01T00:00:00Z" } }
    # primary_network_interface = { network_interface_id = "eni-123" }             # replaces subnet_id/security groups
    # network_interfaces = [{ device_index = 1, network_interface_id = "eni-456" }] # deprecated by AWS
    # secondary_network_interfaces = [{ network_card_index = 1, secondary_subnet_id = "subnet-123" }]
    # timeouts = { create = "10m", update = "10m", delete = "10m", read = "10m" }

    tags = { workload = "example" }
  }
}
