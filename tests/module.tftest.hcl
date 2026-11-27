mock_provider "aws" {
  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  mock_data "aws_ssm_parameter" {
    defaults = {
      insecure_value = "ami-0fedcba9876543210"
    }
  }

  # The provider validates the id format of the template referenced by aws_instance.
  mock_resource "aws_launch_template" {
    defaults = {
      id = "lt-0123456789abcdef0"
    }
  }
}

variables {
  env               = "Dev"
  userDefinedString = "myapp"
  tags              = { environment = "test" }
  vpc_ids           = { main = "vpc-0123456789abcdef0" }
  subnet_ids        = { main = { app = "subnet-0123456789abcdef0" } }
  linux_vm = {
    ami        = "ami-0123456789abcdef0"
    vpc_key    = "main"
    subnet_key = "app"
  }
}

# ---------------------------------------------------------------------------
# naming_convention
# Instance Name tag is <env>-<userDefinedString>-ec2, lowercased and sanitized.
# ---------------------------------------------------------------------------
run "naming_convention" {
  command = plan

  assert {
    condition     = aws_instance.this.tags["Name"] == "dev-myapp-ec2"
    error_message = "Name tag must be <env>-<userDefinedString>-ec2"
  }
}

# ---------------------------------------------------------------------------
# naming_convention_truncation_edge_case
# Leading-hyphen env and an over-long userDefinedString must still produce
# names inside every resource type's limit, with no leading/trailing hyphen.
# ---------------------------------------------------------------------------
run "naming_convention_truncation_edge_case" {
  command = plan

  variables {
    env               = "-prod"
    userDefinedString = "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"
    linux_vm = {
      ami             = "ami-0123456789abcdef0"
      vpc_key         = "main"
      security_group  = {}
      iam_role        = {}
      key_pair        = { public_key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExample" }
      launch_template = {}
      eip             = {}
    }
  }

  assert {
    condition     = length(aws_iam_role.this["enabled"].name) <= 64 && !startswith(aws_iam_role.this["enabled"].name, "-") && !endswith(aws_iam_role.this["enabled"].name, "-")
    error_message = "IAM role name must be <= 64 chars and must not begin or end with a hyphen"
  }
  assert {
    condition     = length(aws_iam_instance_profile.this["enabled"].name) <= 128
    error_message = "Instance profile name must be <= 128 chars"
  }
  assert {
    condition     = length(aws_security_group.this["enabled"].name) <= 255
    error_message = "Security group name must be <= 255 chars"
  }
  assert {
    condition     = length(aws_key_pair.this["enabled"].key_name) <= 255
    error_message = "Key pair name must be <= 255 chars"
  }
  assert {
    condition     = length(aws_launch_template.this["enabled"].name) <= 128 && length(aws_launch_template.this["enabled"].name) >= 3
    error_message = "Launch template name must be 3-128 chars"
  }
  assert {
    condition     = !startswith(aws_instance.this.tags["Name"], "-") && length(aws_instance.this.tags["Name"]) <= 256
    error_message = "Name tag must be <= 256 chars and not begin with a hyphen"
  }
}

# ---------------------------------------------------------------------------
# naming_truncation_boundary
# "dev-" + 45 x "a" + "-bbbb": the 50-char cut lands exactly on the hyphen.
# Without the trim the role would be "dev-aaa...a--role".
# ---------------------------------------------------------------------------
run "naming_truncation_boundary" {
  command = plan

  variables {
    env               = "dev"
    userDefinedString = "${join("", [for i in range(45) : "a"])}-bbbb"
    linux_vm = {
      ami      = "ami-0123456789abcdef0"
      iam_role = {}
    }
  }

  assert {
    condition     = aws_iam_role.this["enabled"].name == "dev-${join("", [for i in range(45) : "a"])}-role"
    error_message = "A hyphen left by truncation must be trimmed before the suffix is appended"
  }
}

# ---------------------------------------------------------------------------
# naming_minimum_length
# ---------------------------------------------------------------------------
run "naming_minimum_length" {
  command = plan

  variables {
    env               = "d"
    userDefinedString = "a"
    linux_vm = {
      ami             = "ami-0123456789abcdef0"
      launch_template = {}
    }
  }

  assert {
    condition     = aws_launch_template.this["enabled"].name == "d-a-lt"
    error_message = "Shortest inputs must still produce a valid launch template name"
  }
}

# ---------------------------------------------------------------------------
# naming_security_group_reserved_prefix
# AWS rejects security group names beginning with "sg-".
# ---------------------------------------------------------------------------
run "naming_security_group_reserved_prefix" {
  command = plan

  variables {
    env               = "sg"
    userDefinedString = "web"
    linux_vm = {
      ami            = "ami-0123456789abcdef0"
      vpc_key        = "main"
      security_group = {}
    }
  }

  assert {
    condition     = !startswith(aws_security_group.this["enabled"].name, "sg-")
    error_message = "Security group name must not begin with sg-"
  }
}

# ---------------------------------------------------------------------------
# naming_custom_name_override
# linux_vm.name replaces the instance name and becomes the base for the
# dependent resources, sanitized against the same charset.
# ---------------------------------------------------------------------------
run "naming_custom_name_override" {
  command = plan

  variables {
    linux_vm = {
      ami      = "ami-0123456789abcdef0"
      name     = "My-Custom_VM!"
      iam_role = {}
    }
  }

  assert {
    condition     = aws_instance.this.tags["Name"] == "my-customvm"
    error_message = "linux_vm.name must override the auto-derived name, sanitized"
  }
  assert {
    condition     = aws_iam_role.this["enabled"].name == "my-customvm-role"
    error_message = "Dependent resources must derive from the custom name"
  }
}

# ---------------------------------------------------------------------------
# naming_per_resource_override
# ---------------------------------------------------------------------------
run "naming_per_resource_override" {
  command = plan

  variables {
    linux_vm = {
      ami             = "ami-0123456789abcdef0"
      vpc_key         = "main"
      security_group  = { name = "Custom-SG" }
      iam_role        = { name = "Custom-Role", profile_name = "Custom-Profile" }
      key_pair        = { name = "Custom-Key", public_key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExample" }
      launch_template = { name = "Custom-LT" }
      eip             = { name = "Custom-EIP" }
      data_disks      = { logs = { name = "Custom-Disk", device_name = "/dev/sdf", size = 10 } }
    }
  }

  assert {
    condition     = aws_security_group.this["enabled"].name == "custom-sg"
    error_message = "security_group.name must override"
  }
  assert {
    condition     = aws_iam_role.this["enabled"].name == "custom-role" && aws_iam_instance_profile.this["enabled"].name == "custom-profile"
    error_message = "iam_role.name and iam_role.profile_name must override"
  }
  assert {
    condition     = aws_key_pair.this["enabled"].key_name == "custom-key"
    error_message = "key_pair.name must override"
  }
  assert {
    condition     = aws_launch_template.this["enabled"].name == "custom-lt"
    error_message = "launch_template.name must override"
  }
  assert {
    condition     = aws_eip.this["enabled"].tags["Name"] == "custom-eip"
    error_message = "eip.name must override"
  }
  assert {
    condition     = aws_ebs_volume.data["logs"].tags["Name"] == "custom-disk"
    error_message = "data_disks.<key>.name must override"
  }
}

# ---------------------------------------------------------------------------
# default_values
# ---------------------------------------------------------------------------
run "default_values" {
  command = plan

  assert {
    condition     = aws_instance.this.instance_type == "t3.micro"
    error_message = "instance_type must default to t3.micro"
  }
  assert {
    condition     = aws_instance.this.associate_public_ip_address == false
    error_message = "No public IP by default"
  }
  assert {
    condition     = aws_instance.this.metadata_options[0].http_tokens == "required"
    error_message = "IMDSv2 must be required by default"
  }
  assert {
    condition     = aws_instance.this.root_block_device[0].encrypted == true && aws_instance.this.root_block_device[0].volume_type == "gp3"
    error_message = "Root volume must default to encrypted gp3"
  }
}

# ---------------------------------------------------------------------------
# subnet_key_resolution
# subnet_key resolves through subnet_ids under vpc_key; a literal
# subnet_id wins; the same subnet key resolves within each VM's own VPC.
# ---------------------------------------------------------------------------
run "subnet_key_resolution" {
  command = plan

  assert {
    condition     = aws_instance.this.subnet_id == "subnet-0123456789abcdef0"
    error_message = "subnet_key must resolve through subnet_ids under vpc_key"
  }
}

run "subnet_id_literal" {
  command = plan

  variables {
    linux_vm = {
      ami       = "ami-0123456789abcdef0"
      subnet_id = "subnet-0999999999999999"
    }
  }

  assert {
    condition     = aws_instance.this.subnet_id == "subnet-0999999999999999"
    error_message = "linux_vm.subnet_id must be used as-is"
  }
}

run "subnet_key_with_vpc_key" {
  command = plan

  variables {
    vpc_ids = { core = "vpc-0aaaaaaaaaaaaaaaa", data = "vpc-0bbbbbbbbbbbbbbbb" }
    subnet_ids = {
      core = { app = "subnet-0aaaaaaaaaaaaaaaa" }
      data = { app = "subnet-0bbbbbbbbbbbbbbbb" }
    }
    linux_vm = {
      ami            = "ami-0123456789abcdef0"
      vpc_key        = "data"
      subnet_key     = "app"
      security_group = {}
    }
  }

  assert {
    condition     = aws_instance.this.subnet_id == "subnet-0bbbbbbbbbbbbbbbb"
    error_message = "The same subnet key must resolve within the VM's own VPC"
  }
  assert {
    condition     = aws_security_group.this["enabled"].vpc_id == "vpc-0bbbbbbbbbbbbbbbb"
    error_message = "The security group must be created in the VPC named by vpc_key"
  }
}

run "subnet_key_needs_vpc_key" {
  command = plan

  variables {
    linux_vm = {
      ami        = "ami-0123456789abcdef0"
      subnet_key = "app"
    }
  }

  expect_failures = [aws_instance.this]
}

run "subnet_key_unknown" {
  command = plan

  variables {
    linux_vm = {
      ami        = "ami-0123456789abcdef0"
      subnet_key = "missing"
    }
  }

  expect_failures = [aws_instance.this]
}

# ---------------------------------------------------------------------------
# tags_are_merged_with_module_tag
# ---------------------------------------------------------------------------
run "tags_are_merged_with_module_tag" {
  command = plan

  variables {
    linux_vm = {
      ami  = "ami-0123456789abcdef0"
      tags = { owner = "team-x", Name = "ignored" }
    }
  }

  assert {
    condition     = aws_instance.this.tags["environment"] == "test" && aws_instance.this.tags["owner"] == "team-x"
    error_message = "Caller-supplied tags must be preserved"
  }
  assert {
    condition     = contains(keys(aws_instance.this.tags), "module")
    error_message = "module tag must be merged into tags"
  }
  assert {
    condition     = aws_instance.this.tags["Name"] == "dev-myapp-ec2"
    error_message = "The naming standard must win over a caller-supplied Name tag"
  }
}

# ---------------------------------------------------------------------------
# optional_features_absent_by_default
# ---------------------------------------------------------------------------
run "optional_features_absent_by_default" {
  command = plan

  assert {
    condition     = length(aws_security_group.this) == 0 && length(aws_vpc_security_group_ingress_rule.this) == 0 && length(aws_vpc_security_group_egress_rule.this) == 0
    error_message = "Security group and rules must not be created by default"
  }
  assert {
    condition     = length(aws_iam_role.this) == 0 && length(aws_iam_instance_profile.this) == 0 && length(aws_iam_role_policy_attachment.this) == 0
    error_message = "IAM resources must not be created by default"
  }
  assert {
    condition     = length(aws_key_pair.this) == 0
    error_message = "Key pair must not be created by default"
  }
  assert {
    condition     = length(aws_ebs_volume.data) == 0 && length(aws_volume_attachment.data) == 0
    error_message = "Data disks must not be created by default"
  }
  assert {
    condition     = length(aws_eip.this) == 0 && length(aws_eip_association.this) == 0
    error_message = "EIP must not be created by default"
  }
  assert {
    condition     = length(aws_launch_template.this) == 0
    error_message = "Launch template must not be created by default"
  }
  assert {
    condition     = length(data.aws_ssm_parameter.ami) == 0
    error_message = "SSM lookup must not happen when ami is set"
  }
}

# ---------------------------------------------------------------------------
# security_group_and_rules
# ---------------------------------------------------------------------------
run "security_group_and_rules" {
  command = plan

  variables {
    linux_vm = {
      ami     = "ami-0123456789abcdef0"
      vpc_key = "main"
      security_group = {
        ingress_rules = {
          ssh = { ip_protocol = "tcp", from_port = 22, to_port = 22, cidr_ipv4 = "10.0.0.0/8" }
        }
        egress_rules = {
          https = { ip_protocol = "tcp", from_port = 443, to_port = 443, cidr_ipv4 = "10.0.0.0/8" }
        }
      }
    }
  }

  assert {
    condition     = aws_security_group.this["enabled"].vpc_id == "vpc-0123456789abcdef0"
    error_message = "Security group must be created in the VPC resolved from vpc_ids"
  }
  assert {
    condition     = length(aws_vpc_security_group_ingress_rule.this) == 1 && aws_vpc_security_group_ingress_rule.this["ssh"].from_port == 22
    error_message = "Ingress rule must be created from ingress_rules"
  }
  assert {
    condition     = length(aws_vpc_security_group_egress_rule.this) == 1 && aws_vpc_security_group_egress_rule.this["https"].to_port == 443
    error_message = "Egress rule must be created from egress_rules and no implicit allow-all"
  }
}

run "security_group_allow_all_egress" {
  command = plan

  variables {
    linux_vm = {
      ami            = "ami-0123456789abcdef0"
      vpc_key        = "main"
      security_group = { allow_all_egress = true }
    }
  }

  assert {
    condition     = aws_vpc_security_group_egress_rule.this["allow-all-egress"].ip_protocol == "-1"
    error_message = "allow_all_egress must add a 0.0.0.0/0 all-protocol rule"
  }
}

run "security_group_requires_vpc_id" {
  command = plan

  variables {
    vpc_ids = {}
    linux_vm = {
      ami            = "ami-0123456789abcdef0"
      vpc_key        = "main"
      security_group = {}
    }
  }

  expect_failures = [aws_security_group.this]
}

# ---------------------------------------------------------------------------
# iam_role_and_profile
# ---------------------------------------------------------------------------
run "iam_role_and_profile" {
  command = plan

  variables {
    linux_vm = {
      ami = "ami-0123456789abcdef0"
      iam_role = {
        enable_ssm          = true
        managed_policy_arns = { cw = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy" }
      }
    }
  }

  assert {
    condition     = aws_iam_instance_profile.this["enabled"].name == "dev-myapp-profile"
    error_message = "Instance profile must be created with the role"
  }
  assert {
    condition     = length(aws_iam_role_policy_attachment.this) == 2 && contains(keys(aws_iam_role_policy_attachment.this), "ssm") && contains(keys(aws_iam_role_policy_attachment.this), "cw")
    error_message = "enable_ssm and managed_policy_arns must each add an attachment"
  }
  assert {
    condition     = aws_instance.this.iam_instance_profile == "dev-myapp-profile"
    error_message = "Instance must use the created profile"
  }
}

run "iam_existing_instance_profile" {
  command = plan

  variables {
    linux_vm = {
      ami                  = "ami-0123456789abcdef0"
      iam_instance_profile = "existing-profile"
    }
  }

  assert {
    condition     = aws_instance.this.iam_instance_profile == "existing-profile" && length(aws_iam_role.this) == 0
    error_message = "iam_instance_profile must reference an existing profile without creating a role"
  }
}

# ---------------------------------------------------------------------------
# key_pair
# ---------------------------------------------------------------------------
run "key_pair" {
  command = plan

  variables {
    linux_vm = {
      ami      = "ami-0123456789abcdef0"
      key_pair = { public_key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExample" }
    }
  }

  assert {
    condition     = aws_key_pair.this["enabled"].key_name == "dev-myapp-key" && aws_instance.this.key_name == "dev-myapp-key"
    error_message = "Key pair must be created and attached"
  }
}

# ---------------------------------------------------------------------------
# data_disks
# ---------------------------------------------------------------------------
run "data_disks" {
  command = plan

  variables {
    linux_vm = {
      ami = "ami-0123456789abcdef0"
      data_disks = {
        data = { device_name = "/dev/sdf", size = 100 }
        logs = { device_name = "/dev/sdg", size = 50, type = "io2", iops = 3000, encrypted = false }
      }
    }
  }

  assert {
    condition     = length(aws_ebs_volume.data) == 2 && length(aws_volume_attachment.data) == 2
    error_message = "One volume and one attachment per data_disks entry"
  }
  assert {
    condition     = aws_ebs_volume.data["data"].encrypted == true && aws_ebs_volume.data["data"].type == "gp3"
    error_message = "Data disks must default to encrypted gp3"
  }
  assert {
    condition     = aws_ebs_volume.data["logs"].type == "io2" && aws_ebs_volume.data["logs"].encrypted == false
    error_message = "Data disk settings must be overridable"
  }
  assert {
    condition     = aws_ebs_volume.data["data"].tags["Name"] == "dev-myapp-ebs-data"
    error_message = "Data disk Name tag must be <base>-ebs-<key>"
  }
}

# ---------------------------------------------------------------------------
# eip
# ---------------------------------------------------------------------------
run "eip" {
  command = plan

  variables {
    linux_vm = {
      ami = "ami-0123456789abcdef0"
      eip = { allow_reassociation = true }
    }
  }

  assert {
    condition     = aws_eip.this["enabled"].domain == "vpc" && aws_eip.this["enabled"].tags["Name"] == "dev-myapp-eip"
    error_message = "EIP must be created in the vpc domain"
  }
  assert {
    condition     = aws_eip_association.this["enabled"].allow_reassociation == true
    error_message = "EIP must be associated with the instance"
  }
}

# ---------------------------------------------------------------------------
# launch_template
# ---------------------------------------------------------------------------
run "launch_template" {
  command = plan

  variables {
    linux_vm = {
      ami = "ami-0123456789abcdef0"
      launch_template = {
        image_id      = "ami-0123456789abcdef0"
        instance_type = "t3.small"
        block_device_mappings = [
          { device_name = "/dev/xvda", ebs = { volume_size = 20 } }
        ]
        tag_specifications = [{ resource_type = "instance", tags = { role = "web" } }]
      }
    }
  }

  assert {
    condition     = aws_launch_template.this["enabled"].name == "dev-myapp-lt" && aws_launch_template.this["enabled"].instance_type == "t3.small"
    error_message = "Launch template must be created from linux_vm.launch_template"
  }
  assert {
    condition     = aws_launch_template.this["enabled"].metadata_options[0].http_tokens == "required"
    error_message = "Launch template must require IMDSv2 by default"
  }
  assert {
    condition     = length(aws_instance.this.launch_template) == 0
    error_message = "Instance must not use the template unless attach_to_instance is set"
  }
}

run "launch_template_instance_requirements" {
  command = plan

  variables {
    linux_vm = {
      ami = "ami-0123456789abcdef0"
      launch_template = {
        image_id = "ami-0123456789abcdef0"
        instance_requirements = {
          memory_mib = { min = 1024 }
          vcpu_count = { min = 1, max = 4 }
        }
      }
    }
  }

  assert {
    condition     = aws_launch_template.this["enabled"].instance_requirements[0].vcpu_count[0].max == 4
    error_message = "instance_requirements must be rendered when configured"
  }
}

run "launch_template_attached_to_instance" {
  command = plan

  variables {
    linux_vm = {
      launch_template = {
        image_id           = "ami-0123456789abcdef0"
        instance_type      = "t3.small"
        attach_to_instance = true
      }
    }
  }

  assert {
    condition     = length(aws_instance.this.launch_template) == 1
    error_message = "attach_to_instance must reference the created template from the instance"
  }
}

# ---------------------------------------------------------------------------
# ami_ssm_parameter
# ---------------------------------------------------------------------------
run "ami_ssm_parameter" {
  command = plan

  variables {
    linux_vm = {
      ami_ssm_parameter = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
    }
  }

  assert {
    condition     = data.aws_ssm_parameter.ami["enabled"].name == "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
    error_message = "ami_ssm_parameter must trigger the SSM lookup"
  }
  assert {
    condition     = aws_instance.this.ami == "ami-0fedcba9876543210"
    error_message = "The instance must use the AMI resolved from SSM"
  }
}

run "ami_takes_precedence_over_ssm_parameter" {
  command = plan

  variables {
    linux_vm = {
      ami               = "ami-0123456789abcdef0"
      ami_ssm_parameter = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
    }
  }

  assert {
    condition     = aws_instance.this.ami == "ami-0123456789abcdef0" && length(data.aws_ssm_parameter.ami) == 0
    error_message = "An explicit ami must win and skip the SSM lookup"
  }
}

run "ami_required" {
  command = plan

  variables {
    linux_vm = {}
  }

  expect_failures = [aws_instance.this]
}

# ---------------------------------------------------------------------------
# user_data
# ---------------------------------------------------------------------------
run "user_data" {
  command = plan

  variables {
    user_data = "#!/bin/bash\necho hello"
  }

  assert {
    condition     = aws_instance.this.user_data == "#!/bin/bash\necho hello"
    error_message = "user_data must be passed through"
  }
}

run "user_data_mutually_exclusive" {
  command = plan

  variables {
    user_data = "#!/bin/bash"
    linux_vm = {
      ami              = "ami-0123456789abcdef0"
      user_data_base64 = "IyEvYmluL2Jhc2g="
    }
  }

  expect_failures = [aws_instance.this]
}

# ---------------------------------------------------------------------------
# instance_options: placement, behaviour, nested blocks
# ---------------------------------------------------------------------------
run "instance_options" {
  command = plan

  variables {
    linux_vm = {
      ami                     = "ami-0123456789abcdef0"
      instance_type           = "m6i.large"
      disable_api_termination = true
      monitoring              = true
      cpu_options             = { core_count = 1, threads_per_core = 1 }
      credit_specification    = { cpu_credits = "unlimited" }
      maintenance_options     = { auto_recovery = "default" }
      metadata_options        = { http_tokens = "optional", http_put_response_hop_limit = 2 }
      root_block_device       = { volume_size = 30, encrypted = false }
      ebs_block_devices       = [{ device_name = "/dev/sdh", volume_size = 5 }]
    }
  }

  assert {
    condition     = aws_instance.this.instance_type == "m6i.large" && aws_instance.this.disable_api_termination == true && aws_instance.this.monitoring == true
    error_message = "Scalar options must be passed through"
  }
  assert {
    condition     = aws_instance.this.cpu_options[0].core_count == 1 && aws_instance.this.credit_specification[0].cpu_credits == "unlimited" && aws_instance.this.maintenance_options[0].auto_recovery == "default"
    error_message = "Optional nested blocks must be rendered when configured"
  }
  assert {
    condition     = aws_instance.this.metadata_options[0].http_tokens == "optional" && aws_instance.this.metadata_options[0].http_put_response_hop_limit == 2
    error_message = "metadata_options must be overridable"
  }
  assert {
    condition     = aws_instance.this.root_block_device[0].volume_size == 30 && aws_instance.this.root_block_device[0].encrypted == false
    error_message = "root_block_device must be overridable"
  }
  assert {
    condition     = length(aws_instance.this.ebs_block_device) == 1
    error_message = "ebs_block_devices must render inline ebs_block_device blocks"
  }
}

run "instance_nested_blocks_absent_by_default" {
  command = plan

  assert {
    condition     = length(aws_instance.this.cpu_options) == 0 && length(aws_instance.this.credit_specification) == 0 && length(aws_instance.this.instance_market_options) == 0 && length(aws_instance.this.launch_template) == 0 && length(aws_instance.this.ebs_block_device) == 0
    error_message = "Optional nested blocks must be absent by default"
  }
}

run "instance_spot_market" {
  command = plan

  variables {
    linux_vm = {
      ami                     = "ami-0123456789abcdef0"
      instance_market_options = { market_type = "spot", spot_options = { max_price = "0.05" } }
    }
  }

  assert {
    condition     = aws_instance.this.instance_market_options[0].market_type == "spot" && aws_instance.this.instance_market_options[0].spot_options[0].max_price == "0.05"
    error_message = "instance_market_options with spot_options must be rendered"
  }
}

# ---------------------------------------------------------------------------
# vpc_security_group_ids: created group and caller-supplied IDs are merged
# ---------------------------------------------------------------------------
run "existing_security_groups" {
  command = plan

  variables {
    linux_vm = {
      ami                    = "ami-0123456789abcdef0"
      vpc_security_group_ids = ["sg-0123456789abcdef0"]
    }
  }

  assert {
    condition     = contains(aws_instance.this.vpc_security_group_ids, "sg-0123456789abcdef0")
    error_message = "Caller-supplied security group IDs must be attached"
  }
}

# ---------------------------------------------------------------------------
# iam_role managed_policy_keys
# Keys resolve through the iam_policy_arns lookup map, like vpc_key through vpc_ids.
# ---------------------------------------------------------------------------
run "managed_policy_keys_resolve_through_iam_policy_arns" {
  command = plan

  variables {
    iam_policy_arns = {
      session-logging = "arn:aws:iam::111111111111:policy/dev-client1-session-logging-policy"
      unused          = "arn:aws:iam::111111111111:policy/unused"
    }
    linux_vm = {
      ami      = "ami-0123456789abcdef0"
      iam_role = { enable_ssm = true, managed_policy_keys = ["session-logging"] }
    }
  }

  assert {
    condition     = toset(keys(aws_iam_role_policy_attachment.this)) == toset(["ssm", "session-logging"])
    error_message = "Each managed_policy_keys entry must add one attachment next to enable_ssm, and unlisted lookup entries none"
  }
  assert {
    condition     = aws_iam_role_policy_attachment.this["session-logging"].policy_arn == "arn:aws:iam::111111111111:policy/dev-client1-session-logging-policy"
    error_message = "A key must attach the ARN it maps to in iam_policy_arns"
  }
}

run "managed_policy_keys_and_arns_combine" {
  command = plan

  variables {
    iam_policy_arns = { session-logging = "arn:aws:iam::111111111111:policy/session" }
    linux_vm = {
      ami = "ami-0123456789abcdef0"
      iam_role = {
        managed_policy_arns = { cw = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy" }
        managed_policy_keys = ["session-logging"]
      }
    }
  }

  assert {
    condition     = toset(keys(aws_iam_role_policy_attachment.this)) == toset(["cw", "session-logging"])
    error_message = "managed_policy_arns and managed_policy_keys must both attach"
  }
}

run "an_unknown_managed_policy_key_is_rejected" {
  command = plan

  variables {
    iam_policy_arns = { session-logging = "arn:aws:iam::111111111111:policy/session" }
    linux_vm = {
      ami      = "ami-0123456789abcdef0"
      iam_role = { managed_policy_keys = ["nope"] }
    }
  }

  expect_failures = [aws_iam_role.this]
}
