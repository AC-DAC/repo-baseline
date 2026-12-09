# PROJECT NAME

What this is, who uses it, and what "working" means for it, in two or three sentences.

This file is loaded in every Claude Code session here, so it holds current state and standing
rules only. Commands and setup are in `README.md`; dated session notes go in `docs/history.md`.
Point to the file that owns a fact (code, config, README) instead of copying it here: copies
drift.

## How it fits together

| Part | Runs on | Notes |
|---|---|---|
| | | |

## Done means

- The tests and hooks pass (`TEST COMMAND`).
- Anything deployed has been checked where it runs.
- Anything worth remembering has a dated note in `docs/history.md`.

## Standing rules

Each rule says what to do, when it applies and why. Delete a rule when its reason is gone.

- **A migration deletes what it replaces, in the same change.** When code, styles or docs move
  to a new form, remove the old form as each piece is converted, and list what's left under
  Open items. Why: a half-finished migration leaves two systems side by side, and the old one
  goes stale without anyone noticing (a CSS migration once left 140 of 175 rules dead).

## Open items

What's next, what's parked, and why.
