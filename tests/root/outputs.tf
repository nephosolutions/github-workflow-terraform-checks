# SPDX-FileCopyrightText: 2026 NephoSolutions srl
# SPDX-License-Identifier: Apache-2.0

output "label" {
  description = "The pet name with its prefix."
  value       = module.label.label
}
