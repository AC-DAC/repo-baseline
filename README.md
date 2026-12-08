# repo-baseline

The shared starting point for every AC-DAC repository: one place for the git hooks, the Renovate settings and the CI starters, so each repo pulls them in rather than keeping a copy that drifts.

## What's here

| File | What it is | How a repo uses it |
|---|---|---|
| `lefthook/base.yml` | Shared git hooks: private-terms check, gitleaks on staged changes, a block on secret-bearing files (`.env`, keys, Terraform state), and a gitleaks scan of history before a push | Pulled in through lefthook `remotes` (see `templates/lefthook.yml`) |
| `default.json` | Shared Renovate preset: recommended config, Brisbane timezone, 7-day release age, dependency dashboard, labels for major and security updates | `"extends": ["local>AC-DAC/repo-baseline"]` in the repo's `renovate.json` |
| `templates/lefthook.yml` | A repo's `lefthook.yml`: the remote plus room for its own checks | Copy into a new repo |
| `templates/pull_request_template.md` | PR description with **Verified** / **Not verified** / **After merging**, so each PR says what was actually checked | Copy to `.github/pull_request_template.md` |
| `templates/ci-node.yml`, `templates/ci-python.yml` | CI starters that run the repo's checks on every pull request | Copy to `.github/workflows/ci.yml` and trim |

## New repo checklist

1. Copy `templates/lefthook.yml` to the repo root, add the repo's own checks, then run `lefthook install`.
2. Code repos: add a `renovate.json` that extends this preset, and add the repo to the self-hosted Renovate workflow and the Renovate app.
3. Code repos with tests: copy a CI starter.
4. Copy `templates/pull_request_template.md` to `.github/pull_request_template.md`.
5. Turn on Dependabot alerts (Settings → Code security), and secret scanning for public repos.

## Keeping it current

Renovate (the self-hosted run in homelab) reads this repo too: `renovate.json` points its GitHub Actions manager at `templates/` as well as `.github/workflows/`, so the CI starters' pinned actions stay current.

## Changing the baseline

A change to `lefthook/base.yml` reaches every repo on its next `lefthook install` (or when lefthook refreshes its cached copy), so test it in one repo first.
