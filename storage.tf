resource "aws_ebs_volume" "data" {
  for_each = try(var.linux_vm.data_disks, {})

  availability_zone          = try(each.value.availability_zone, aws_instance.this.availability_zone)
  size                       = try(each.value.size, null)
  type                       = try(each.value.type, "gp3")
  iops                       = try(each.value.iops, null)
  throughput                 = try(each.value.throughput, null)
  encrypted                  = try(each.value.encrypted, true)
  kms_key_id                 = try(each.value.kms_key_id, null)
  snapshot_id                = try(each.value.snapshot_id, null)
  multi_attach_enabled       = try(each.value.multi_attach_enabled, null)
  final_snapshot             = try(each.value.final_snapshot, null)
  outpost_arn                = try(each.value.outpost_arn, null)
  volume_initialization_rate = try(each.value.volume_initialization_rate, null)

  # Tags - Merging tags provided by ESLZ with tags provided by the user
  tags = merge(var.tags, try(each.value.tags, {}), local.module_tag, { Name = local.data-disk-names[each.key] })

  dynamic "timeouts" {
    for_each = try(each.value.timeouts, null) != null ? [each.value.timeouts] : []
    content {
      create = try(timeouts.value.create, null)
      update = try(timeouts.value.update, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}

resource "aws_volume_attachment" "data" {
  for_each = try(var.linux_vm.data_disks, {})

  device_name                    = each.value.device_name
  volume_id                      = aws_ebs_volume.data[each.key].id
  instance_id                    = aws_instance.this.id
  force_detach                   = try(each.value.force_detach, null)
  skip_destroy                   = try(each.value.skip_destroy, null)
  stop_instance_before_detaching = try(each.value.stop_instance_before_detaching, null)
}
