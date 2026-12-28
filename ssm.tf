resource "aws_ssm_parameter" "runner_config" {
  name  = local.runner_config_key
  type  = "SecureString"
  value = local.runner_config
  tags  = local.common_tags

  lifecycle {
    precondition {
      condition = !var.environment_ca_bundle_use_instance_role || (
        var.environment_ca_bundle_s3_object_arn != "" &&
        (var.custom_ca_trust_bundle == var.environment_ca_bundle_s3_object_arn ||
        (startswith(var.custom_ca_trust_bundle, "s3://") && "arn:aws:s3:::${trimprefix(var.custom_ca_trust_bundle, "s3://")}" == var.environment_ca_bundle_s3_object_arn))
      )
      error_message = "Instance-role CA downloads require an exact ARN matching the canonical S3 URI or ARN in custom_ca_trust_bundle."
    }
  }
}
