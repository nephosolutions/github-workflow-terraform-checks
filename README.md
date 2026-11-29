# github-actions-template

Template of NephoSolutions' shared GitHub Actions (`github-action-<name>`) and shared workflows
(`github-workflow-<name>`). Every such repository is generated from it, and it is the **canonical source of the
lifecycle copies**: the files every repository needs to be reviewed, checked and released, copied rather than called.
Other templates (`terraform-module-template`, an application template) copy them from here and keep each file's SPDX
copyright and license header. A change to a copy is made here first and then carried into the copies, one pull request
per repository.

**This template never releases.** Its release job skips itself on any template repository, so it doesn't hand a
`CHANGELOG.md` or a manifest version to the repositories generated from it.

<!-- In a generated repository: replace the heading with the repository's name and the two paragraphs above with one
or two sentences on what the action or shared workflow does and who calls it. Placeholders below: NAME is the
repository's name, WORKFLOW the shipped workflow's file name without .yaml, JOB its job id. -->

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

`Pull Request Check`, `actionlint` and `YAML Lint` are the required checks on `main`, set by
[github-organization](https://github.com/nephosolutions/github-organization) on this template and every repository
generated from it. They are the job names, so rename a job there first.

## After generating this repository

Work through this once, then delete this section.

1. **Manifest:** the repository exists because of its entry in github-organization's `manifests/github-actions.yaml`
   (under `actions:` or `workflows:`), which also sets its rulesets, required checks and `release` environment.
   Change those settings there, never by hand.
2. **Release App:** set up what [Release App](#release-app) lists. NephoSolutions maintainers follow the runbook
   [docs/github-actions.md](https://github.com/nephosolutions/github-organization/blob/main/docs/github-actions.md)
   in github-organization: the App's IDs go into the manifest entry (`release_app`), its private key into the
   `release` environment's secret `RELEASE_PLEASE_PRIVATE_KEY`.
3. **Until the App is wired, the release job fails on every push to `main`** with an error that links
   [Release App](#release-app). That's expected. Once it is, the next push to `main` (or a `workflow_dispatch` on
   `main`) opens the release pull request.
4. **Action repositories** add `"exclude-paths": [".github"]` to the package in `release-please-config.json`, so a
   change to their own CI cuts no release. Workflow repositories don't: their shipped workflow lives in
   `.github/workflows/`, and excluding it would swallow its releases.
5. **Add what the repository ships:**
   - an action: `action.yml` at the repository root, so callers reference it as `nephosolutions/NAME@<sha>`;
   - a shared workflow: `.github/workflows/WORKFLOW.yaml` with `on: workflow_call`, next to the lifecycle workflows.

   Test it from the repository's own CI on pull requests, so every pull request tests the code under review:
   - An action can run itself with `uses: ./` in its own required job, for example a lint action in its lint job
     in place of the pinned release. The trade-off: the pull request then also changes the check that judges it; the
     code owner's review of the last push guards that.
   - A shared workflow runs itself as a job with `uses: ./.github/workflows/WORKFLOW.yaml`.
   - Test that an action fails when it should, in one job: run it on the clean input, which must pass; then add a
     broken input, run it again with an `id` and `continue-on-error: true`, and check that
     `steps.<id>.outcome == 'failure'`. A single run that is expected to fail is also satisfied by a broken install;
     the passing first run rules that out.

   A test job becomes a required check through the manifest entry's `required_checks` in github-organization.

   Add a Dependabot entry in `.github/dependabot.yml` for every other ecosystem the shipped code uses (for example
   `pip` for a hashed `requirements.txt` next to `action.yml`), with the same schedule, group and `deps` prefix and a
   7-day cooldown, so its versions are kept current and reach callers as a patch release. Keep the `nephosolutions/*`
   exception from the cooldown only where our own packages can appear; none is on PyPI, for example. After a
   Dependabot bump, a pin in a hashed `requirements.txt` carries the hashes of every file of its version (all wheels
   and the source distribution), so the hashes don't pin the platform: the action checks the runner itself.
6. **License:** the repository is Apache-2.0 like this template. Keep the SPDX headers
   (`SPDX-FileCopyrightText`, `SPDX-License-Identifier`) on the copied files, and `REUSE.toml`, which covers the
   files without one, as the [REUSE specification](https://reuse.software) describes. A repository that isn't meant
   to be open source deletes or replaces `LICENSE`, `LICENSES/` and `REUSE.toml`'s license entries.

   Files the repository adds itself (`action.yml`, the shipped workflow, a `requirements.txt`, test fixtures) start
   with the same two lines, `# SPDX-FileCopyrightText: <year> NephoSolutions srl` and
   `# SPDX-License-Identifier: Apache-2.0` (`requirements.txt` takes `#` comments too). Files that can't carry a
   comment go into `REUSE.toml`'s `path` list.
7. **Keep `.github/actionlint.yaml`** while jobs run on `ubuntu-26.04`: actionlint 1.7.12 reports the label as
   unknown without it, which fails the required `actionlint` check.
8. Replace the placeholders in this README, delete the usage section that doesn't fit, and fill in
   [Interface](#interface).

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

NephoSolutions maintainers: the setup procedure (App naming, the manifest entry that sets variable, environment and
ruleset through Terraform, key rotation) is the runbook
[docs/github-actions.md](https://github.com/nephosolutions/github-organization/blob/main/docs/github-actions.md) in
github-organization.

## Usage

Pin the commit SHA of a release, with its version as a comment. A tag can be moved and a branch moves on its own; a
SHA runs exactly the code that was reviewed and released. Take the SHA of a `vX.Y.Z` tag from the releases, not a
commit in between:

```sh
git ls-remote https://github.com/nephosolutions/NAME.git refs/tags/v1.0.0
```

### Action

```yaml
steps:
  - uses: nephosolutions/NAME@<sha> # v1.0.0
    with:
      # …
```

### Shared workflow

```yaml
jobs:
  JOB:
    uses: nephosolutions/NAME/.github/workflows/WORKFLOW.yaml@<sha> # v1.0.0
    permissions:
      # what the Interface section lists
    with:
      # …
    secrets:
      # each one by name; never `secrets: inherit`
```

A called workflow gets at most the permissions its caller grants. Grant them on the calling job and keep
`permissions: {}` at the top of the calling workflow. GitHub reports its checks as `<calling job name> / <called job
name>`.

### Keeping the pin current

Dependabot's `github-actions` ecosystem proposes the next release's SHA and rewrites the version comment. Exclude
`nephosolutions/*` from the cooldown, so our own releases arrive without waiting (see this repository's
`.github/dependabot.yml`).

## Interface

What callers depend on. Changing any of it incompatibly (a renamed job, a removed or renamed input or output, a new
required input or secret, more permissions) is a major release.

| Item | Value |
|------|-------|
| Inputs | |
| Secrets | |
| Outputs | |
| Permissions the caller must grant | |
| Job (shared workflow) | `JOB` (id and name) |
| Runner | `ubuntu-26.04` |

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

**Dependabot `deps` bumps of the repository's own CI:** an action repository excludes `.github` from its releases, so
they cut none. A workflow repository ships from `.github/workflows/` and accepts the occasional patch release that
changes nothing for callers.

**No release loops:** a shared workflow never calls another shared workflow, neither in what it ships nor in its CI,
and actions don't use each other in a cycle. Otherwise a release of one would be proposed to the other, whose release
would be proposed back, and so on. A shared workflow may use actions; their releases reach its callers as a patch.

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
- Never `pull_request_target`, and never `workflow_run` with secrets: both run with the base repository's secrets on
  code a pull request can influence.
- Run `actionlint` and `yamllint .` before pushing, the same as CI: errors fail, warnings (line length) only show.
  `.yamllint` exempts `.github/workflows/` from `line-length`: pinned `uses:` lines don't fit 120 characters, and
  actionlint checks those files.
