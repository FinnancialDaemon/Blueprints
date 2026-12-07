# Predictor (S14), draft spec

**Status:** draft 2026-12-07, written with `design.md` v2.1 (4.6 S14, D33 closed, D44). Nothing is built. Interfaces are those of the blueprint (IF-S31 to IF-S34, IF-B8); any change needs the owner's approval (R13). **Not verified:** nothing ran; Registrar-Hub's read API and the Screener's `/v1/grades` are specs, not live.

## 1. Purpose
Advisory score for a published thesis, trained only on the public record. It never filters, triages or reorders candidates, never replaces the Counsel's veto or the user's decision, and holds no user data or money.

## 2. Process
- **Daemon** `predictor serve`, port 8708 (8808 for instance `live`), loopback, `GET /v1/health` public; tokens `pd_`, scope `read`; stdlib `ThreadingHTTPServer` like the siblings.
- **Jobs** `predictor train`, `predictor score` (started by S7 after `registrar-hub track`). PG advisory lock per job kind; exit codes 0/1/2/3/4 as the Screener.
- **Database** `predictor`, role `predictor`; append-only tables `models`, `evaluations`, `scores`, `token_audit`, `settings_history`.
- **Layout and users:** component of mode A under `finndaemon`; state in `var/predictor/`, secrets in `etc/secrets/predictor/`.

## 3. Inputs (read only, `read` tokens, R2)
Registrar-Hub: `/v1/theses`, `/theses/{id}/outcome`, `/stats`. Screener: `/v1/ideas`, `/v1/grades`, `/v1/runs`. Point-in-time: a feature is used only if its `as_of` is on or before the thesis's `received_at` session.

## 4. Method
1. **Baselines first:** null and random, then `rule_v0` (moved from `Registrar/src/predictor`).
2. **Walk-forward** evaluation with a holdout, no look-ahead (`pit`); results stored per model version.
3. **Learned model only** when closed, filled outcomes reach the owner's `min_sample_size` (unset: train nothing, say so).
4. A score always carries `model_version`, `trained_through`, `sample_size`, `status` (`ok`, `below_minimum`, `no_model`).

## 5. REST (all `/v1`, additive only)
`GET /v1/health`; `GET /v1/scores?thesis_id=` and `/v1/scores/{thesis_id}`; `GET /v1/models`. Through the Proxy as `/predictor/v1/...` (GET only).

## 6. Owner's numbers, never defaulted
`min_sample_size`, training cadence, evaluation windows, any acceptance threshold for promoting a model. Unset means refuse and name the missing one.

## 7. Tests first
Standalone guard (no imports of sibling packages); point-in-time property tests; no figure below the minimum; score carries model version; no route writes; token scope; `float` never used for money fields; Registrar no longer imports the baselines and `tests/test_layering.py` stays green.

## 8. Open
Feature set and model family (owner's call at build time, behind the unchanged interface); the external calibrated scorer port (D27) attaches here, built only after enough graded records exist.
