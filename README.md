# github-workflow-terraform-checks

NephoSolutions' shared static Terraform checks, as a reusable workflow: `terraform fmt`, `terraform init` (without
backend), `terraform validate` and `terraform test` for each root module, and TFLint, reported as one check,
**Terraform Checks**. Repositories with root modules and Terraform module repositories call it from their pull request
workflows. It plans and applies nothing.

## Usage

Pin the commit SHA of a release, with its version as a comment. A tag can be moved and a branch moves on its own; a
SHA runs exactly the code that was reviewed and released. Take the SHA of a `vX.Y.Z` tag from the releases, not a
commit in between:

```sh
git ls-remote https://github.com/nephosolutions/github-workflow-terraform-checks.git refs/tags/v1.0.0
```

A called workflow gets at most the permissions its caller grants. Grant them on the calling job and keep
`permissions: {}` at the top of the calling workflow. GitHub reports its checks as `<calling job name> / <called job
name>`: require **`<calling job name> / Terraform Checks`**, e.g. `Terraform / Terraform Checks`. Run the calling
workflow on every pull request without a `paths` filter; a required check that doesn't run blocks the pull request.

### Root modules

The default: one root in `terraform/`, local modules in `terraform/modules/`. A repository with several roots lists
them in `roots`.

```yaml
name: Terraform

on:
  pull_request:
    branches:
      - main

permissions: {}

jobs:
  terraform:
    name: Terraform
    uses: nephosolutions/github-workflow-terraform-checks/.github/workflows/terraform-checks.yaml@<sha> # v1.0.0
    permissions:
      contents: read
    with:
      terraform_version: 1.17.2
      # roots: '["terraform/root-a", "terraform/root-b"]'
    secrets:
      # An API token for the private registry at app.terraform.io. Pass it by name, never `secrets: inherit`.
      # Runs that a dependency update bot triggers may only see that bot's own secrets: store a registry-only token
      # there under the same name.
      TF_API_TOKEN: ${{ secrets.TF_API_TOKEN }}
```

Required check: `Terraform / Terraform Checks`. A root that uses the private registry (`source =
"app.terraform.io/…"`) fails without `TF_API_TOKEN`; a repository that uses only the public registry can leave the
secret out. The early check for the token is best-effort (see [What it checks](#what-it-checks)): a private source it
misses fails at `terraform init` instead, with the registry's authentication error.

### A module repository

One module at the repository root, with `examples/` and `tests/` inside. List the root and each example in `roots`:
an example is a root module that calls the module, so validating it catches a change to the module that breaks its
callers, such as a renamed variable. `tflint_recursive` lints the root and every module below it (`modules/`,
`examples/`) in one job; `terraform_versions` validates and tests the module and its examples with each version, for
example the current one and the oldest one it supports. Callers' workspaces often run older versions
than CI, and an expression can pass on one version and fail on another: Terraform 1.7.0 evaluates both sides of `||`
and `&&`, so a validation like `var.x == null || contains(…, var.x)` fails there.

```yaml
jobs:
  terraform:
    name: Terraform
    uses: nephosolutions/github-workflow-terraform-checks/.github/workflows/terraform-checks.yaml@<sha> # v1.0.0
    permissions:
      contents: read
    with:
      roots: '[".", "examples/basic"]'
      tflint_recursive: true
      # terraform fmt uses terraform_version; validate and test run once per terraform_versions entry.
      terraform_version: 1.17.2
      terraform_versions: '["1.17.2", "1.7.0"]'
```

Required check: `Terraform / Terraform Checks`. A public repository can call this workflow because this repository is
public too.

### Keeping the pin current

Dependabot's `github-actions` ecosystem proposes the next release's SHA and rewrites the version comment. Exclude
`nephosolutions/*` from the cooldown, so our own releases arrive without waiting (see this repository's
`.github/dependabot.yml`).

## What it checks

| Job | What it does |
|-----|--------------|
| **Prepare** | Checks and expands the inputs: `terraform_version` must not be empty, `validate_env` must be `NAME=value` lines, `roots` and `tflint_paths` must each be one JSON list of relative paths in the repository (no leading `/`, no `..`), every root must be a directory, and every explicit tflint path must match at least one directory; `terraform_versions` must be one non-empty JSON list. Paths are normalised (`./terraform/` and `terraform/./` are `terraform`), repeated versions are dropped, and with `tflint_recursive` a tflint path below another one is dropped. A mistake fails here rather than linting nothing. |
| **Terraform fmt** | `terraform fmt -check -diff -recursive` over the whole repository, with `terraform_version`. |
| **Validate `<root>`** | Per root, and per Terraform version with `terraform_versions` (then named `Validate <root> (Terraform <version>)`): fails without `TF_API_TOKEN` if the root uses the private registry (best-effort, see below), then `terraform init -backend=false`, `terraform validate` (with `validate_env`) and, if the root has `*.tftest.hcl` or `*.tftest.json` files in it or in `tests/`, `terraform test`. |
| **TFLint `<path>`** | Per tflint path, in that path: `tflint --init` and `tflint` with the repository's `.tflint.hcl` if there is one, otherwise with the path's own; `--recursive` with `tflint_recursive`. The plugins are cached by the hash of every `.tflint.hcl`. |
| **Terraform Checks** | The one check to require: fails unless every job above succeeded or was skipped because it had nothing to do. |

`TF_API_TOKEN` reaches only the token check and `terraform init`, which installs the modules; validate, test and
the actions don't get it.

The token check is best-effort: it looks for `source = "app.terraform.io/…"` lines in the `.tf` files of the root and
of every directory below it, local modules there included; for root `.` that is the whole repository, so a private
source in a directory that isn't a root can ask for the token too. A private source it doesn't see (in a `.tf.json`
file, a one-line `module` block, a local module outside the root or a `module` block in a `*.tftest.hcl` file) still
fails without the token, at `terraform init` or `terraform test`, with the registry's authentication error instead of
the check's message.

The workflow knows nothing about any provider. If your provider configuration needs values during validation that
only the platform running your plans sets, pass placeholders in `validate_env`, one `NAME=value` per line. For example,
the GitHub provider with an empty `app_auth {}` block, configured through environment variables, needs:

```yaml
    with:
      validate_env: |
        GITHUB_APP_ID=0
        GITHUB_APP_INSTALLATION_ID=0
        GITHUB_APP_PEM_FILE=placeholder
```

They reach `terraform validate` only. `terraform test` doesn't get them, because a provider that reads them there
would act on placeholders. Never put secrets in `validate_env`: workflow inputs aren't masked in the logs.

Nothing is retried: when a download fails because a service is down (e.g. a 504 from github.com), re-run the failed
jobs once the service is back.

## Interface

What callers depend on. Changing any of it incompatibly (a renamed job, a removed or renamed input or output, a new
required input or secret, more permissions) is a major release.

| Item | Value |
|------|-------|
| Inputs | `terraform_version` (required): the Terraform version the workspaces run, e.g. `1.17.2`; fmt uses it, and so do validate and test unless `terraform_versions` is set.<br>`roots` (default `'["terraform"]'`): JSON list of the root modules to init, validate and test; relative directories in the repository, no discovery or globs, may be empty. A module repository passes the root and each example, e.g. `'[".", "examples/basic"]'`.<br>`tflint_paths` (default `""`): JSON list of directories to lint; an entry that isn't an existing directory is expanded as a bash glob (with `**`), and each entry must match at least one directory. Empty: the roots and `terraform/modules/*`. `'[]'` lints nothing.<br>`tflint_recursive` (boolean, default `false`): lint each tflint path with `tflint --recursive`.<br>`terraform_versions` (default `""`): JSON list of Terraform versions to validate and test each root with. Empty: `terraform_version` only.<br>`validate_env` (default `""`): environment variables for `terraform validate` only, as `NAME=value` lines; non-secret placeholders for what the code's provider configuration needs during validation. Not passed to `terraform test`.<br>`tflint_version` (default `v0.66.0`) and `tflint_checksums` (default: the SHA-256 of that version's `tflint_linux_amd64.zip`): the TFLint version and the checksums its download must match. Change both together, from the release's `checksums.txt`; an empty `tflint_checksums` skips the verification. |
| Secrets | `TF_API_TOKEN` (optional): API token for the private registry at `app.terraform.io`, used as `TF_TOKEN_app_terraform_io` by the token check and `terraform init` only, to fetch private registry modules. |
| Outputs | none |
| Permissions the caller must grant | `contents: read` |
| Job (shared workflow) | `result`, named `Terraform Checks`: callers require `<calling job name> / Terraform Checks`. The other jobs' names may change in a minor release. |
| Runner | `ubuntu-26.04` |

TFLint's rulesets and their versions stay in each caller's `.tflint.hcl`; this workflow pins only TFLint itself. The
TFLint job runs no `terraform init`, so TFLint evaluates local module calls only, its default
(`call_module_type = "local"`). A `.tflint.hcl` with `call_module_type = "all"` or `"module"` fails on calls to
registry modules, which aren't installed there.

## Migrating

### From another reusable workflow with the same interface

A calling job that already passes `roots`, `tflint_paths`, `terraform_version` and `TF_API_TOKEN` to a reusable
workflow whose result job is named `Terraform Checks` keeps its inputs, secret and required check. Replace the `uses:`
line and grant the permission on the calling job:

```diff
 jobs:
   terraform:
     name: Terraform
-    uses: <owner>/<repository>/.github/workflows/terraform-checks.yaml@<sha> # vX.Y.Z
+    uses: nephosolutions/github-workflow-terraform-checks/.github/workflows/terraform-checks.yaml@<sha> # v1.0.0
+    permissions:
+      contents: read
     with:
       terraform_version: 1.17.2
     secrets:
       TF_API_TOKEN: ${{ secrets.TF_API_TOKEN }}
```

The required check stays `Terraform / Terraform Checks`. The jobs run on `ubuntu-26.04`, and TFLint is the pinned
`tflint_version`, verified by its checksum: a finding that a newer TFLint adds appears when a release of this workflow
updates the pin.

This workflow sets no provider placeholders of its own. If your previous workflow set environment variables for
`terraform validate` (such as the GitHub provider's `GITHUB_APP_*` above) and your roots need them, pass them in
`validate_env`; otherwise `terraform validate` fails on the missing provider arguments.

### From checks defined in the calling workflow

Repositories that define the jobs themselves (for example `fmt`, `validate`, `tflint` and a result job named
`Terraform Checks`) replace them with one calling job, as in [Usage](#usage). The required check's name changes from
`Terraform Checks` to `<calling job name> / Terraform Checks`: change it in the repository's ruleset or branch
protection in the same step, or the pull request waits for a check that no longer runs.

## Tests

`.github/workflows/test.yaml` tests this workflow from the pull request under review, on the fixtures in `tests/`,
which use only the public registry. Every job is meant to succeed; none fails by design.

| Check | What it tests |
|-------|---------------|
| `Roots / Terraform Checks` | Calls the workflow (`uses: ./.github/workflows/terraform-checks.yaml`) in roots mode on `tests/root`: a provider from the public registry, a local module, a `terraform test`, a `cloud` block that `init -backend=false` skips, tflint paths given as a glob. |
| `Module / Terraform Checks` | Calls it in module mode on `tests/module` and its example as roots: validate and test with two Terraform versions, `tflint --recursive` over the module and its example. |
| `Failure cases` | What must fail, without failing a job: it reads the Prepare and private registry guard scripts from `terraform-checks.yaml` and runs them. Malformed inputs must exit with their error, valid inputs must expand as documented (paths normalised, nested paths dropped with `tflint_recursive`, repeated versions dropped), and the guard must ask for the token, with its message, only for a real private module source, not a commented-out one; `validate_env` must reach `terraform validate`, checked with a stand-in `terraform`. It runs the TFLint init and lint scripts on a lint path that has its own `.tflint.hcl` and none at the root, and checks that `terraform validate` rejects `tests/invalid` for its undeclared variable. |

A job that calls a reusable workflow can't use `continue-on-error`, so the failure cases don't call the workflow:
they run its scripts, read from the workflow file, which take their inputs from `env` for that reason. A change to those scripts is therefore what
gets tested.

`tests/invalid` stays formatted: `terraform fmt -recursive` of the other test jobs covers it too. The fixtures also
pass this repository's lint checks, which don't read `.tf` files. `.tflint.hcl` at the root configures TFLint for the
fixtures only.

## Lifecycle copies

| File | What it does |
|------|--------------|
| `.github/workflows/pull-request.yaml` | Job **Pull Request Check**: the pull request's title is a Conventional Commit (or GitHub's `Revert "…"`), its description has a *Why* and a *What* section and at least 30 characters besides them. Bots are exempt from the description check, not the title check. |
| `.github/workflows/lint.yaml` | Jobs **actionlint** (lints the workflows) and **YAML Lint** (lints every YAML file against `.yamllint`), each running a NephoSolutions action pinned by SHA: [github-action-actionlint](https://github.com/nephosolutions/github-action-actionlint) and [github-action-yamllint](https://github.com/nephosolutions/github-action-yamllint), which hold the tools' pinned versions and checksums. The actionlint action needs `curl`, `tar`, `sha256sum` and `shellcheck` on the runner and fails without them, so it can't run in a `container:` job. |
| `.github/workflows/release.yaml` | Job **Release Please**: opens the release pull request and tags `vX.Y.Z`, as the repository's own release App. Skipped on template repositories. |
| `.github/dependabot.yml` | Weekly grouped update of the action pins, prefix `deps`, a 7-day cooldown except for `nephosolutions/*`. |
| `.github/CODEOWNERS` | `@nephosolutions/github-actions-maintainers` owns everything. |
| `.github/pull_request_template.md` | The *Why* and *What* sections the Pull Request Check asks for. |
| `.github/actionlint.yaml` | Declares the `ubuntu-26.04` runner label. Keep it: actionlint 1.7.12 reports the label as unknown without it, which fails the required `actionlint` check. |
| `.yamllint`, `.editorconfig` | Linter and editor settings. |
| `release-please-config.json`, `.release-please-manifest.json` | One package at the root, tags `vX.Y.Z` from 1.0.0, one `CHANGELOG.md`. |
| `REUSE.toml`, `LICENSES/Apache-2.0.txt` | Copyright and license of the files without an SPDX header (this README, the pull request template, the two JSON files, the `CHANGELOG.md` release-please creates), and the license text where [REUSE](https://reuse.software) looks for it. `LICENSE` holds the same text for GitHub. |

They are copied from [github-actions-template](https://github.com/nephosolutions/github-actions-template), the
canonical source: a change to one is made there first and then carried into the copies. `Pull Request Check`,
`actionlint` and `YAML Lint` are the required checks on `main`, set in the organization's repository settings (managed
as code) on every repository generated from the template, together with this repository's test checks. They are the
job names, so rename a job there first.

## Release App

The release job (`.github/workflows/release.yaml`) runs release-please as a GitHub App of this repository's own,
never with `GITHUB_TOKEN`:

- **Why an App:** a pull request opened with `GITHUB_TOKEN` doesn't start its checks until a maintainer approves them,
  so the release pull request's required checks would wait. And the tag ruleset below rejects tags from anyone else.
- **Why one per repository:** an App's private key can mint a token for every repository the App is installed on.
  With a shared App, anyone who can change a workflow in one repository could tag a release in another.

What the job needs:

1. **The App:** installed only on this repository, webhook off, with these repository permissions and no access to
   anything else:

   | Permission | Access | Used for |
   |------------|--------|----------|
   | Contents | Read and write | The release commit, tags and releases |
   | Pull requests | Read and write | The release pull request |
   | Issues | Read and write | release-please's labels (`autorelease: pending` / `tagged`) |
   | Metadata | Read-only | Always required |

   Deliberately no **Workflows** permission: with it, a leaked token could add a workflow that grants itself any
   `GITHUB_TOKEN` scope, OIDC included. release-please doesn't need it. The job requests exactly the three permissions
   above for its token, so an App without one of them fails when the token is created.
2. **The client ID** as the repository variable `RELEASE_PLEASE_CLIENT_ID`. It isn't secret.
3. **The private key** as the secret `RELEASE_PLEASE_PRIVATE_KEY` of an environment named `release` that only `main`
   may deploy from, admins included. Never as a repository secret: that reaches workflows on any branch, so anyone
   with push could mint an App token there.
4. **A ruleset covering all tags** (creation, update, deletion) whose only bypass actor besides admins is the App, so
   only merged code releases.

Until all of this is set up, the job fails on every push to `main` with a pointer to this section.

Maintainers in the nephosolutions organization follow its internal runbook for this setup.

## Versions

The repository is released as a whole by [release-please](https://github.com/googleapis/release-please): tags
`vX.Y.Z` from 1.0.0 on, one `CHANGELOG.md`. Pull requests are squash-merged, so the pull request's title is the
commit message release-please reads; the Pull Request Check makes sure it's a Conventional Commit.

| Commit | Release | Use for |
|--------|---------|---------|
| `feat:` | minor | a new optional input or output, new behaviour that passes what passed before |
| `fix:` | patch | a fix |
| `deps:` | patch | updates of what callers run. Dependabot uses this prefix, so callers receive security fixes. |
| `feat!:`, `fix!:` or a `BREAKING CHANGE:` footer | major | an incompatible change of the [Interface](#interface) |
| `ci:`, `docs:`, `chore:`, `refactor:`, `style:`, `test:`, `build:` | none | the rest; not listed in the changelog |

**TFLint updates are made by hand:** the dependency update bot updates the action pins, not the `tflint_version`
default. Update `tflint_version` and `tflint_checksums` together, from the release's `checksums.txt`, as a `deps:`
pull request (a patch release).

**Dependabot `deps` bumps of the repository's own CI:** a workflow repository ships from `.github/workflows/`, next to
its CI, and accepts the occasional patch release that changes nothing for callers.

**No release loops:** a shared workflow never calls another shared workflow, neither in what it ships nor in its CI,
and actions don't use each other in a cycle. Otherwise a release of one would be proposed to the other, whose release
would be proposed back, and so on. A shared workflow may use actions; their releases reach its callers as a patch.
The self-test calls this repository's own workflow (`./`), which is no loop.

### Reviewing a Dependabot pull request

The diff shows only the new SHA and version comment. Open the compare link in the pull request's description (or
`https://github.com/<owner>/<repo>/compare/<old-sha>...<new-sha>`) and read what changed in the action itself, and its
release notes; for a major update, check what callers must change. Never auto-merge the update of an action or
workflow that receives a secret or `id-token: write`.

## Contributing

- Branch off `main` and open a pull request with a Conventional Commit title and the template's *Why* and *What*.
  `main` takes changes only through a pull request that passes the required checks and has a code owner's approval
  of its last push; a new push dismisses earlier approvals. Pull requests are squash-merged. Admins can bypass the
  rules, but only through a pull request, where the bypass stays visible.
- Pin every action to a full commit SHA with its version as a comment, and run jobs on a fixed runner image
  (`ubuntu-26.04`), not `ubuntu-latest`.
- Give every workflow `permissions: {}` at the top, and each job only what it needs.
- Pass values into `run:` scripts through `env:`, never as `${{ }}` expressions inside the script.
- No job fails as its intended result: a negative test asserts the expected failure inside a job that itself
  succeeds (a step with `continue-on-error: true` and a check of its `outcome`), so every check on a pull request is
  green when the change is right.
- Never `pull_request_target`, and never `workflow_run` with secrets: both run with the base repository's secrets on
  code a pull request can influence.
- Run `actionlint` and `yamllint .` before pushing, the same as CI: errors fail, warnings (line length) only show.
  `.yamllint` exempts `.github/workflows/` from `line-length`: pinned `uses:` lines don't fit 120 characters, and
  actionlint checks those files.
- Keep `.github/actionlint.yaml` while jobs run on `ubuntu-26.04`: actionlint 1.7.12 reports the label as unknown
  without it, which fails the required `actionlint` check.
- Files the repository adds start with `# SPDX-FileCopyrightText: <year> NephoSolutions srl` and
  `# SPDX-License-Identifier: Apache-2.0` (Terraform files and `.tflint.hcl` take `#` comments too). Files that can't
  carry a comment go into `REUSE.toml`'s `path` list.
