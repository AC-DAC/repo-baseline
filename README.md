# repo-baseline

The shared starting point for every AC-DAC repository: one place for the git hooks, the Renovate settings and the CI starters, so each repo pulls them in rather than keeping a copy that drifts.

## What's here

| File | What it is | How a repo uses it |
|---|---|---|
| `lefthook/base.yml` | Shared git hooks: private-terms check, gitleaks on staged changes, a block on secret-bearing files (`.env`, keys, Terraform state), and a gitleaks scan of history before a push | Pulled in through lefthook `remotes` (see `templates/lefthook.yml`) |
| `default.json` | Shared Renovate preset: weekly schedule (security any time), minor/patch automerge on green CI, 7-day release age, dependency dashboard, labels for major and security updates | `"extends": ["local>AC-DAC/repo-baseline"]` in the repo's `renovate.json` |
| `templates/lefthook.yml` | A repo's `lefthook.yml`: the remote plus room for its own checks | Copy into a new repo |
| `templates/pull_request_template.md` | PR description with **Verified** / **Not verified** / **After merging**, so each PR says what was actually checked | Copy to `.github/pull_request_template.md` |
| `templates/CLAUDE.md` | A lean starting `CLAUDE.md`: current state, "done means", standing rules with their reasons, open items. Session notes go in `docs/history.md`, not here | Copy to the repo root and fill in |
| `templates/ci-node.yml`, `templates/ci-python.yml` | CI starters that run the repo's checks on every pull request | Copy to `.github/workflows/ci.yml` and trim |
| `templates/gitleaks.yml` | Secret scan on GitHub's side for **private** repos, where GitHub's own secret scanning isn't available on a personal account. Catches a secret pushed without the local hooks; detects, can't prevent | Copy to `.github/workflows/gitleaks.yml` (the script does this for private repos) |

## New repo

```sh
scripts/new-repo.sh NAME                      # private, gitleaks scan only (no test CI yet), Renovate without automerge
scripts/new-repo.sh NAME --ci node            # adds the Node CI starter (or --ci python) and automerge
scripts/new-repo.sh NAME --public             # also turns on secret scanning
scripts/new-repo.sh NAME --ci node --no-automerge   # CI can't vouch for updates, or a merge is a deploy
scripts/new-repo.sh NAME --existing           # retrofit an existing clone (branch + PR; never overwrites a file)
scripts/new-repo.sh NAME --dry-run            # show what would happen
```

It creates the repo (private by default) and clones it beside this one, adds the files below, installs the hooks, commits, turns on Dependabot alerts (secret scanning if public; the gitleaks workflow if private) and automatic deletion of merged branches, and opens a homelab PR adding the repo to the Renovate run. **One step stays manual:** give the Renovate app access to the repo (github.com/settings/installations → homelab-renovate-acdac → Configure) **before** merging that homelab PR.

**Security policy:** nothing to add per repo. `AC-DAC/.github` holds a default `SECURITY.md` (report vulnerabilities by email) that GitHub shows on every repo without its own.

## New repo checklist (what the script does)

1. Copy `templates/lefthook.yml` to the repo root, add the repo's own checks, then run `lefthook install`.
2. Code repos: add a `renovate.json` that extends this preset, and add the repo to the self-hosted Renovate workflow and the Renovate app. **No CI, or CI that can't vouch for updates? Turn automerge off in that `renovate.json`** (see How updates flow).
3. Code repos with tests: copy a CI starter.
4. Copy `templates/pull_request_template.md` to `.github/pull_request_template.md`.
5. Copy `templates/CLAUDE.md` to the repo root and fill it in.
6. Turn on Dependabot alerts (Settings → Code security), and secret scanning for public repos. Private repos: copy `templates/gitleaks.yml` to `.github/workflows/gitleaks.yml` instead.
7. Turn on **Automatically delete head branches** (Settings → General → Pull Requests), so merged branches don't pile up.

## How updates flow

- Renovate (self-hosted, homelab) opens PRs **once a week, on Monday (Brisbane)**. The window is the whole day because GitHub starts scheduled runs hours late (with a 6am cutoff, the 14 Dec 2026 run missed it and no updates opened). Security fixes come any time.
- **Minor, patch, pin and digest** updates merge themselves once CI passes (merge commit). Majors are labelled `major-update` and wait for a person.
- A repo turns automerge off in its own `renovate.json` when CI can't vouch for an update: homelab (no test CI; a merge is a deploy), EchoVoice (CI can't run MLX), and Grotto's native/model packages.
- An automerged update reaches `main`, not production: deployed apps still change only when deployed.

## Keeping it current

Renovate (the self-hosted run in homelab) reads this repo too: `renovate.json` points its GitHub Actions manager at `templates/` as well as `.github/workflows/`, so the CI starters' pinned actions stay current.

## Changing the baseline

A change to `lefthook/base.yml` reaches every repo on its next `lefthook install` (or when lefthook refreshes its cached copy), so test it in one repo first.
