## The runs share one state, in order: the first creates the VM, the next ones plan against it.
mock_provider "aws" {
  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  mock_data "aws_ssm_parameter" {
    defaults = {
      insecure_value = "ami-0aaaaaaaaaaaaaaaa"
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
    ami_ssm_parameter = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
    vpc_key           = "main"
    subnet_key        = "app"
  }
}

run "a_new_vm_is_created_from_the_image_the_configuration_names" {
  command = apply

  assert {
    condition     = aws_instance.this.ami == "ami-0aaaaaaaaaaaaaaaa"
    error_message = "A new VM must be created from the image the SSM parameter resolves to"
  }
}

run "a_newer_ssm_image_does_not_change_an_existing_vm" {
  command = plan

  override_data {
    target = data.aws_ssm_parameter.ami["enabled"]
    values = {
      insecure_value = "ami-0bbbbbbbbbbbbbbbb"
    }
  }

  assert {
    condition     = aws_instance.this.ami == "ami-0aaaaaaaaaaaaaaaa"
    error_message = "A newer image published to the SSM parameter must not change the existing VM"
  }
}

run "a_newer_ami_in_the_configuration_does_not_change_an_existing_vm" {
  command = plan

  variables {
    linux_vm = {
      ami        = "ami-0cccccccccccccccc"
      vpc_key    = "main"
      subnet_key = "app"
    }
  }

  assert {
    condition     = aws_instance.this.ami == "ami-0aaaaaaaaaaaaaaaa"
    error_message = "An image changed in the configuration is not applied to an existing VM"
  }
}
