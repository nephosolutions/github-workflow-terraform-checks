# SPDX-FileCopyrightText: 2026 NephoSolutions srl
# SPDX-License-Identifier: Apache-2.0

output "greeting" {
  description = "The greeting."
  value       = "Hello, ${var.name}!"
}
