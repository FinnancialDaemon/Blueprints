# docs/branch_merge_notes_2026-12-26.md
# Blueprints branch merge notes, 2026-12-26.
# Current branch: wip/2026-12-26-workitems (do not switch branches).
#
# commits-ahead = `git log --oneline main..origin/<branch> | wc -l`
# "ported" = file copied verbatim into docs/ under this task.

## docs-2026-12-16-night
commits-ahead vs main: 0
files ported: no

## docs-2026-12-17
commits-ahead vs main: 0
files ported: no

## docs/operator-tutorial-2026-12-24
commits-ahead vs main: 1
files ported: no

## docs/operator-tutorial-flow-c-2026-12-24
commits-ahead vs main: 3
files ported: no

## docs/pending-fix-flow-c-2026-12-24
commits-ahead vs main: 1
files ported: yes -> docs/pending_to_fix.md

## proposal/desk-vix-regime-2026-12-24
commits-ahead vs main: 1
files ported: yes -> docs/proposal_2026-12-24_desk_vix_regime_check.md

## v2.2 cut criteria
The v2.2 cut may proceed only after both of the following:
- Gate 2 green on a real Linux server (VERIFICATION_GATE2.md)
- first live-run review completed
No v2.2 cut before both conditions are met.
