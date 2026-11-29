# SPDX-FileCopyrightText: 2026 NephoSolutions srl
# SPDX-License-Identifier: Apache-2.0
#
# TFLint configuration for this repository's self-test (.github/workflows/test.yaml). Callers keep their own
# .tflint.hcl with their rulesets and versions; the shared workflow only runs TFLint with it.
#
# The ruleset is installed from GitHub rather than the bundled copy, so tflint --init and its GITHUB_TOKEN are tested
# too.
plugin "terraform" {
  enabled = true
  preset  = "recommended"
  version = "0.17.0"
  source  = "github.com/terraform-linters/tflint-ruleset-terraform"
}
