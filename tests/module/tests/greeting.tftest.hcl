# SPDX-FileCopyrightText: 2026 NephoSolutions srl
# SPDX-License-Identifier: Apache-2.0

variables {
  name = "world"
}

run "greets" {
  command = plan

  assert {
    condition     = output.greeting == "Hello, world!"
    error_message = "Unexpected greeting: ${output.greeting}"
  }
}

run "rejects_an_empty_name" {
  command = plan

  variables {
    name = ""
  }

  expect_failures = [var.name]
}
