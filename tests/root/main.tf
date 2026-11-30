# SPDX-FileCopyrightText: 2026 NephoSolutions srl
# SPDX-License-Identifier: Apache-2.0

resource "random_pet" "this" {
  length = var.length
}

module "label" {
  source = "./modules/label"

  prefix = "fixture"
  name   = random_pet.this.id
}
