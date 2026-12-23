mock_provider "aws" {
  override_during = plan

  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  mock_data "aws_region" {
    defaults = {
      region = "us-east-1"
      name   = "us-east-1"
    }
  }

  mock_resource "aws_service_discovery_service" {
    defaults = {
      arn = "arn:aws:servicediscovery:us-east-1:123456789012:service/srv-internal-runner"
    }
  }

  mock_resource "aws_secretsmanager_secret" {
    defaults = {
      arn = "arn:aws:secretsmanager:us-east-1:123456789012:secret:internal-runner-tls"
    }
  }

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/test-runner-role"
    }
  }

  mock_resource "aws_iam_instance_profile" {
    defaults = {
      name = "test-environment-profile"
    }
  }

  mock_resource "aws_security_group" {
    defaults = {
      id = "sg-00000000000000001"
    }
  }

  mock_resource "aws_s3_bucket" {
    defaults = {
      bucket = "gitpod-test-bucket"
    }
  }

  mock_resource "aws_ssm_parameter" {
    defaults = {
      arn = "arn:aws:ssm:us-east-1:123456789012:parameter/test-config"
    }
  }
}

mock_provider "random" {}

variables {
  runner_id         = "019d6999-807b-7e52-ab6f-c9202f13ecf2"
  runner_token      = "test-token"
  vpc_id            = "vpc-00000000000000000"
  runner_subnet_ids = ["subnet-00000000000000000"]
}

run "restricted_runner_plans_without_ingress_inputs" {
  command = plan

  assert {
    condition     = output.runner_config_parameter_name == "/gitpod/runner/019d6999-807b-7e52-ab6f-c9202f13ecf2"
    error_message = "the wrapper must forward runner configuration outputs from the restricted child module."
  }

  assert {
    condition     = can(regex("^[0-9]{8}\\.[0-9]+$", output.release_version)) && output.ssh_port == 29222
    error_message = "the wrapper must inherit the root module release and SSH output contract."
  }

  assert {
    condition     = output.ecs_cluster_name == "ona-runner-2ec33d556332a866-ona-cluster"
    error_message = "the wrapper must preserve the root module runner_name default."
  }
}

run "custom_runner_name_is_forwarded" {
  command = plan

  variables {
    runner_name = "defense"
  }

  assert {
    condition     = output.ecs_cluster_name == "defense-2ec33d556332a866-ona-cluster"
    error_message = "the wrapper must forward runner_name to the root module."
  }
}

# Rendered child task definitions are checked by test-restricted-runner-settings.sh.
run "ca_proxy_defaults" {
  command = plan
}

run "ca_proxy_custom" {
  command = plan

  variables {
    proxy_config = {
      http_proxy  = "http://proxy.example.com:3128"
      https_proxy = "http://proxy.example.com:3129"
      all_proxy   = "socks5://proxy.example.com:1080"
      no_proxy    = "localhost,127.0.0.1,.internal,.amazonaws.com,169.254.0.0/16,app.gitpod.io,.corp.example"
    }
    custom_ca_trust_bundle                  = "s3://gitpod-example/shared/ca-bundle.pem"
    environment_ca_bundle_s3_object_arn     = "arn:aws:s3:::gitpod-example/shared/ca-bundle.pem"
    environment_ca_bundle_use_instance_role = true
  }
}

run "ca_proxy_partial" {
  command = plan

  variables {
    proxy_config = {
      https_proxy = "http://proxy.example.com:3128"
    }
  }
}

run "api_endpoint_default" {
  command = plan
}

run "api_endpoint_custom" {
  command = plan

  variables {
    api_endpoint = "https://ona.example.com/api"
  }
}

run "pre_created_iam_passthrough" {
  command = plan
  variables {
    pre_created_iam_roles = {
      ecs_task            = "arn:aws:iam::123456789012:role/customer/platform/customer-ecs-task"
      environment         = "arn:aws:iam::123456789012:role/customer/platform/customer-environment"
      proxy               = "ignored-malformed-proxy"
      attach_iam_policies = true
    }
    environment_instance_profile_name = "customer-environment-profile"
  }
  override_data {
    target = module.runner.data.aws_iam_role.pre_created["ecs_task"]
    values = { arn = "arn:aws:iam::123456789012:role/customer/platform/customer-ecs-task" }
  }
  override_data {
    target = module.runner.data.aws_iam_role.pre_created["environment"]
    values = { arn = "arn:aws:iam::123456789012:role/customer/platform/customer-environment" }
  }
  override_data {
    target = module.runner.data.aws_iam_instance_profile.environment
    values = { name = "customer-environment-profile", role_arn = "arn:aws:iam::123456789012:role/customer/platform/customer-environment" }
  }
  assert {
    condition     = output.ecs_task_role_arn == var.pre_created_iam_roles.ecs_task && output.environment_role_arn == var.pre_created_iam_roles.environment && output.environment_instance_profile_name == var.environment_instance_profile_name && output.proxy_role_arn == null
    error_message = "The restricted wrapper must forward supplied roles/profile and always ignore the proxy."
  }
}
