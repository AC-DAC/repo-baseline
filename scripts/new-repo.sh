#!/usr/bin/env bash
# new-repo.sh — start (or retrofit) an AC-DAC repo on the shared baseline.
#
#   scripts/new-repo.sh NAME [--public] [--ci node|python|none] [--no-renovate]
#                            [--no-automerge] [--existing] [--dry-run] [--local-only DIR]
#
# Does: create the GitHub repo (private by default) and clone it next to repo-baseline,
# or use an existing clone (--existing); copy the hooks file, PR template, CLAUDE.md, CI starter,
# the gitleaks workflow (private repos) and renovate.json from templates/; lefthook install; commit (new repo: to main; existing:
# a branch + PR); turn on Dependabot alerts (and secret scanning if public) and automatic
# deletion of merged branches; open a homelab PR adding the repo to the Renovate run.
# Leaves to you: give the Renovate app access to the repo BEFORE merging the homelab PR
# (github.com/settings/installations → homelab-renovate-acdac → Configure).
#
# Automerge is on only with --ci node|python: without tests, nothing vouches for an update.
# --no-automerge  turns it off with --ci too (CI can't vouch for updates, or a merge is a deploy)
# --dry-run       print what would happen; change nothing
# --local-only    write the files into DIR (git init) and stop: no GitHub calls (for testing)
set -euo pipefail

OWNER="AC-DAC"
BASE="$(cd "$(dirname "$0")/.." && pwd)"         # repo-baseline
ROOT="$(dirname "$BASE")"                         # ~/Documents/Github
T="$BASE/templates"

name=""; vis="private"; ci="none"; renovate=1; automerge=1; existing=0; dry=0; local_dir=""
while [ $# -gt 0 ]; do
  case "$1" in
    --public) vis="public" ;;
    --ci) ci="${2:?--ci needs node|python|none}"; shift ;;
    --no-renovate) renovate=0 ;;
    --no-automerge) automerge=0 ;;
    --existing) existing=1 ;;
    --dry-run) dry=1 ;;
    --local-only) local_dir="${2:?--local-only needs a directory}"; shift ;;
    -h|--help) sed -n '2,18p' "$0"; exit 0 ;;
    -*) echo "unknown option: $1" >&2; exit 2 ;;
    *) name="$1" ;;
  esac
  shift
done
[ -n "$name" ] || { echo "usage: $0 NAME [options]  (--help)" >&2; exit 2; }
case "$ci" in node|python|none) ;; *) echo "--ci must be node, python or none" >&2; exit 2 ;; esac
[ "$ci" != none ] || automerge=0
[[ "$name" =~ ^[A-Za-z0-9._-]+$ ]] || { echo "repo name: letters, digits, . _ - only" >&2; exit 2; }

run() { if [ "$dry" = 1 ]; then echo "  would run: $*"; else "$@"; fi; }
say() { echo "▶ $*"; }

for tool in git lefthook gitleaks; do command -v "$tool" >/dev/null || { echo "missing: $tool (brew install $tool)" >&2; exit 1; }; done
if [ -z "$local_dir" ]; then
  command -v gh >/dev/null || { echo "missing: gh" >&2; exit 1; }
  gh auth status >/dev/null 2>&1 || { echo "gh is not logged in (gh auth login)" >&2; exit 1; }
fi

# --- 1. the repo ---------------------------------------------------------------------
if [ -n "$local_dir" ]; then
  dir="$local_dir"; say "local-only: writing into $dir"
  run mkdir -p "$dir"; [ "$dry" = 1 ] || git -C "$dir" init -q -b main
elif [ "$existing" = 1 ]; then
  dir="$ROOT/$name"; [ -d "$dir/.git" ] || { echo "no clone at $dir" >&2; exit 1; }
  [ -z "$(git -C "$dir" status --porcelain)" ] || { echo "$dir has uncommitted changes" >&2; exit 1; }
  vis="$(gh repo view "$OWNER/$name" --json visibility -q .visibility | tr 'A-Z' 'a-z')"
  say "retrofitting $OWNER/$name ($vis)"
  run git -C "$dir" switch -q main; run git -C "$dir" pull -q --ff-only
  run git -C "$dir" switch -q -c chore/repo-baseline
else
  dir="$ROOT/$name"
  [ ! -e "$dir" ] || { echo "$dir already exists (use --existing to retrofit)" >&2; exit 1; }
  ! gh repo view "$OWNER/$name" >/dev/null 2>&1 || { echo "$OWNER/$name already exists on GitHub (use --existing)" >&2; exit 1; }
  say "creating $OWNER/$name ($vis)"
  run gh repo create "$OWNER/$name" "--$vis" --clone=false
  run git clone -q "git@github.com:$OWNER/$name.git" "$dir"
  [ "$dry" = 1 ] || { git -C "$dir" symbolic-ref HEAD refs/heads/main; }
fi

# --- 2. files from templates ---------------------------------------------------------
put() { # put SRC DEST: copy unless DEST exists (never overwrite a repo's own file)
  if [ -e "$dir/$2" ]; then echo "  keep existing $2"; else run mkdir -p "$(dirname "$dir/$2")"; run cp "$1" "$dir/$2"; echo "  + $2"; fi
}
say "adding baseline files"
if [ -e "$dir/lefthook.yml" ]; then
  grep -q "repo-baseline" "$dir/lefthook.yml" && echo "  keep existing lefthook.yml (already on the baseline)" \
    || echo "  ! lefthook.yml exists and doesn't use the baseline: add the remotes block from templates/lefthook.yml by hand"
elif [ "$dry" = 1 ]; then echo "  + lefthook.yml"
else sed '/^# pre-commit:/,$d' "$T/lefthook.yml" > "$dir/lefthook.yml"; echo "  + lefthook.yml"; fi
put "$T/pull_request_template.md" ".github/pull_request_template.md"
put "$T/CLAUDE.md" "CLAUDE.md"
[ "$ci" = none ] || put "$T/ci-$ci.yml" ".github/workflows/ci.yml"
[ "$vis" = public ] || put "$T/gitleaks.yml" ".github/workflows/gitleaks.yml"   # private: no GitHub secret scanning
if [ "$renovate" = 1 ]; then
  if [ -e "$dir/renovate.json" ]; then echo "  keep existing renovate.json"
  elif [ "$dry" = 1 ]; then echo "  + renovate.json (automerge $([ $automerge = 1 ] && echo on || echo off))"
  else
    if [ "$automerge" = 1 ]; then
      printf '%s\n' '{' '  "$schema": "https://docs.renovatebot.com/renovate-schema.json",' '  "extends": [' '    "local>AC-DAC/repo-baseline"' '  ]' '}' > "$dir/renovate.json"
    else
      cat > "$dir/renovate.json" <<'JSON'
{
  "$schema": "https://docs.renovatebot.com/renovate-schema.json",
  "extends": [
    "local>AC-DAC/repo-baseline"
  ],
  "packageRules": [
    {
      "description": "No automerge here: CI can't vouch for updates in this repo.",
      "matchUpdateTypes": ["minor", "patch", "pin", "digest", "major"],
      "automerge": false
    }
  ]
}
JSON
    fi
    echo "  + renovate.json (automerge $([ $automerge = 1 ] && echo on || echo off))"
  fi
fi
if [ "$dry" = 0 ]; then
  # `set -e` ignores a failure on the left of &&: without this the commit and push below went ahead
  # with no private-terms or gitleaks check.
  if ! (cd "$dir" && lefthook install >/dev/null && lefthook dump >/dev/null); then
    echo "lefthook could not be installed in $dir: stopped before the first commit" >&2; exit 1
  fi
  echo "  lefthook installed"
fi

[ -n "$local_dir" ] && { say "local-only: done (no commit, no GitHub changes)"; exit 0; }

# --- 3. commit ----------------------------------------------------------------------
what="hooks, PR template, CLAUDE.md"; [ "$ci" = none ] || what="$what, CI ($ci)"; [ "$renovate" = 1 ] && what="$what, Renovate"
say "committing"
run git -C "$dir" add -A
if [ "$dry" = 1 ]; then echo "  would commit: Repo baseline: $what"
elif ! git -C "$dir" diff --cached --quiet; then
  git -C "$dir" commit -q -m "Repo baseline: $what

From AC-DAC/repo-baseline (scripts/new-repo.sh)."
  if [ "$existing" = 1 ]; then
    git -C "$dir" push -q -u origin HEAD
    gh pr create -R "$OWNER/$name" --base main --title "Repo baseline: $what" \
      --body "Applied with repo-baseline's \`scripts/new-repo.sh --existing\`. Review the added files; nothing existing was overwritten."
  else
    git -C "$dir" push -q -u origin main
  fi
else
  echo "  nothing new to commit: already on the baseline"
  [ "$existing" = 1 ] && git -C "$dir" switch -q main && git -C "$dir" branch -q -D chore/repo-baseline
fi

# --- 4. GitHub settings -------------------------------------------------------------
say "GitHub settings"
run gh api -X PUT "repos/$OWNER/$name/vulnerability-alerts" --silent; [ "$dry" = 1 ] || echo "  Dependabot alerts on"
if [ "$vis" = public ]; then
  run gh api -X PATCH "repos/$OWNER/$name" -f 'security_and_analysis[secret_scanning][status]=enabled' --silent; [ "$dry" = 1 ] || echo "  secret scanning on"
fi
run gh api -X PATCH "repos/$OWNER/$name" -F delete_branch_on_merge=true --silent; [ "$dry" = 1 ] || echo "  merged branches deleted automatically"

# --- 5. Renovate run (homelab PR) ---------------------------------------------------
if [ "$renovate" = 1 ]; then
  wf="$ROOT/homelab/.github/workflows/renovate.yml"
  if grep -qE "AC-DAC/$name(,|[[:space:]]|$)" "$wf" 2>/dev/null; then echo "  already in homelab's Renovate run"
  else
    say "homelab PR: add $name to the Renovate run"
    if [ "$dry" = 0 ]; then
      [ -z "$(git -C "$ROOT/homelab" status --porcelain)" ] || {
        echo "  ! homelab has uncommitted changes, so no PR there: commit them, then run this again with --existing" >&2; exit 1; }
      git -C "$ROOT/homelab" switch -q main && git -C "$ROOT/homelab" pull -q --ff-only
      git -C "$ROOT/homelab" switch -q -c "chore/renovate-$name"
      sed -i '' -E "s#(          repositories: [^[:space:]]+)#\1,$name#; s#(          RENOVATE_REPOSITORIES: [^[:space:]]+)#\1,$OWNER/$name#" "$wf"
      git -C "$ROOT/homelab" commit -q -m "Renovate: add $name" -- .github/workflows/renovate.yml
      git -C "$ROOT/homelab" push -q -u origin HEAD
      gh pr create -R "$OWNER/homelab" --base main --title "Renovate: add $name" \
        --body "Adds $name to the Renovate run. **Before merging:** give the homelab-renovate-acdac app access to $name, or the token step fails and Renovate stops for every repo."
      git -C "$ROOT/homelab" switch -q main
    else echo "  would open a homelab PR adding $name"; fi
  fi
fi

echo
echo "✓ $OWNER/$name is on the baseline."
[ "$renovate" = 1 ] && echo "  Still yours: github.com/settings/installations → homelab-renovate-acdac → Configure → add $name, THEN merge the homelab PR."
[ "$ci" = none ] && [ ! -e "$dir/.github/workflows/ci.yml" ] && echo "  No CI: copy a starter later if the repo gets code (templates/ci-node.yml, ci-python.yml), then turn automerge on by removing packageRules from renovate.json."
exit 0
