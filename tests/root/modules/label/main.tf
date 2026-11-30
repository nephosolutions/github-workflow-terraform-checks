# SPDX-FileCopyrightText: 2026 NephoSolutions srl
# SPDX-License-Identifier: Apache-2.0

terraform {
  required_version = ">= 1.7.0"
}

variable "prefix" {
  description = "Prefix of the label."
  type        = string
}

variable "name" {
  description = "Name to label."
  type        = string
}

output "label" {
  description = "The name with its prefix."
  value       = "${var.prefix}-${var.name}"
}
