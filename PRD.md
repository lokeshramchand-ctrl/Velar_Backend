# Product requirements

**Velar** turns a Google Pay statement PDF into categorized transactions, anomaly signals and grounded explanations, and proves the parse is complete by reconciling against the totals printed on the statement.

## Shipped

| Capability | Where |
|---|---|
| Upload a (possibly password-protected) Google Pay PDF; 202 + pollable job | `routers/statements.py`, `routers/jobs.py` |
| Parse and categorize every transaction; re-uploads and overlaps are idempotent | `statements/`, `engines/rule_engine.py` |
| Reconcile parsed sent/received totals against the statement's printed totals | `statements/reconciliation.py` |
| Per-statement analytics: totals, categories, top merchants, daily trend, recurring payments | `analytics/statement_analytics.py` |
| Insights (LLM with deterministic fallback), recurring-price changes, anomaly signals | `insights/`, `analytics/anomaly_detection.py` |
| Grounded `/v1/explain`: refuses without retrieved context, filters prompt injection, falls back deterministically | `ai/` |
| Accounts: register, login, single-use rotating refresh tokens, logout | `routers/auth.py` |
| Operator dashboard: users (enable/disable/role), statements, jobs, overview | `admin-dashboard/`, `routers/admin.py` |
| Mobile app: sign in, upload, overview, signals, activity, per-transaction explanation | `frontend/` |

## Success criteria

- Every statement reports `reconciliation_ok`; `true` on the bundled real statement (184 transactions).
- `/v1/explain` never reaches the LLM with empty context and always returns a grounded answer or an explicit error.
- A stolen, replayed refresh token ends every session of that user.

## Out of scope (removed on purpose)

Email verification and password reset, device tracking and attestation, in-app updater, user category corrections / active learning, clustering and knowledge graph, merchant memory states, a task queue (see `ARCHITECTURE.md` §5), Prometheus and drift-report endpoints. Each can come back from git history.

## Open

- Statement formats other than Google Pay.
- Replicas and surviving restarts (needs the task queue described in `ARCHITECTURE.md` §5).
- Email-based account recovery.
