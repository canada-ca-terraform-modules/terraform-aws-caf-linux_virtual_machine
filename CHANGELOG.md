# Changelog

## [Unreleased]

### Changed

- The root and EBS volumes of the instance carry the provider's default tags, the module's `tags` and their own `tags` (which
  win), read through a new `aws_default_tags` data source. The provider applies its default tags to a volume only when the
  instance is created, so a later change of the default tags now reaches the volumes in place. When `volume_tags` is set it
  owns the tags of every volume, merged over the same default and module tags, and the block devices carry none; a
  precondition rejects `volume_tags` beside a block device's `tags` (the provider rejects both together). Existing instances
  plan an in-place update of their volumes' tags. New `volume_tags` test file.

## v1.1.0

- The instance ignores changes to `ami` after creation (`lifecycle { ignore_changes = [ami] }`), so a newer image behind `ami_ssm_parameter` no longer replaces a running VM. Consequence: an image changed in the configuration is not applied to an existing VM either; replace it on purpose as described in the README, Image changes. The ESLZ example comment no longer says a new image replaces the instance.
- `linux_vm.iam_role.managed_policy_keys` attaches policies by key, resolved through the new `iam_policy_arns`
  lookup map (a precondition rejects an unknown key), so a policy can be defined once and shared by many VMs.

## v1.0.0

- Initial release, aligned with aws provider 6.68.0.
- `aws_instance` with every argument and nested block exposed through the single `linux_vm` object.
- Optional security group with standalone ingress/egress rules, IAM role + instance profile (+ SSM and managed policy attachments), key pair, data EBS volumes and attachments, Elastic IP and association, and a full-schema launch template.
- Secure defaults: IMDSv2 required, encrypted gp3 root and data volumes, no public IP, no implicit egress.
