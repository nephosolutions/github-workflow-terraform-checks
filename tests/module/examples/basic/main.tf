# SPDX-FileCopyrightText: 2026 NephoSolutions srl
# SPDX-License-Identifier: Apache-2.0

terraform {
  required_version = ">= 1.7.0"
}

module "greeting" {
  source = "../.."

  name = "world"
}

output "greeting" {
  description = "The example's greeting."
  value       = module.greeting.greeting
}
