# SPDX-FileCopyrightText: 2026 NephoSolutions srl
# SPDX-License-Identifier: Apache-2.0
#
# Fixture of the self-test: a root module like an HCP Terraform workspace's. init -backend=false skips the cloud block.
terraform {
  required_version = ">= 1.7.0"

  cloud {
    organization = "example"

    workspaces {
      name = "terraform-checks-fixture"
    }
  }

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9"
    }
  }
}
