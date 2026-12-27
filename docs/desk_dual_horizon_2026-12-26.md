<!--
  File: docs/desk_dual_horizon_2026-12-26.md
  Purpose: spec for Desk dual-horizon evaluation (D85, 2026-12-26): every
  idea is graded for both the short-term DAY/SHORT class (1-3 sessions)
  and the mid-term SWING class (5/10/15 sessions); Registrar-Hub stores
  idea_grade rows for both. The Desk-repo code change is a follow-up
  (out of scope for Blueprints).
  Date: 2026-12-26
-->

# Desk dual-horizon evaluation (2026-12-26)

## Requirement (D85)

The Desk must evaluate every idea for BOTH horizons:

- short-term: DAY/SHORT class, 1-3 trading sessions
- mid-term: SWING class, 5/10/15 sessions

## What the Desk emits per idea

- The Desk prompt, the deterministic Validator, and the frozen
  daily-bar evidence produce two horizon grades per idea: one for
  DAY/SHORT and one for SWING.
- Each grade carries its horizon class, its session window, and the
  supporting evidence (bars, levels, news) frozen for that horizon.

## Registrar-Hub storage

- Registrar-Hub stores `idea_grade` rows for both horizons per idea
  (one row per (idea, horizon class)). Grades are append-only and
  never overwritten.

## Scope note

- This document is a Blueprints spec only. The actual Desk-repo code
  change (prompt, Validator, evidence, grade emission) is a follow-up
  in the Desk repo and is out of scope here.

## Cross-refs

- D85 in DECISIONS.md (2026-12-26 owner decision).
- Dual-horizon bullet in design.md section 1.
- DAY/SHORT 1-3-session horizon class (owner decision 2026-12-26).
- SWING 5/10/15 class and grading D26 in design.md.
