# SPDX-FileCopyrightText: 2026 NephoSolutions srl
# SPDX-License-Identifier: Apache-2.0
#
# Deliberately invalid, for the self-test's negative case: terraform validate must fail on the undeclared variable.
# It is formatted and inits without downloads, so only validate fails. Keep it that way: terraform fmt -recursive of
# the other test jobs covers this directory too.
terraform {
  required_version = ">= 1.7.0"
}

output "greeting" {
  description = "Refers to a variable that isn't declared."
  value       = var.undeclared
}
