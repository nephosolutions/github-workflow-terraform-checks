# SPDX-FileCopyrightText: 2026 NephoSolutions srl
# SPDX-License-Identifier: Apache-2.0

run "plans_a_pet" {
  command = plan

  assert {
    condition     = random_pet.this.length == 2
    error_message = "The pet name has ${random_pet.this.length} words, expected 2."
  }
}
