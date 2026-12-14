# Architecture

All backend code lives in `backend/`; paths below are relative to it unless prefixed.

## 1. System

```
Flutter app (frontend/)   ─┐
                            ├─ X-Velar-API-Key + JWT ─▶ FastAPI (app.py, one process) ─▶ MongoDB (system of record)
Next.js admin (BFF)       ─┘                                   │                      ─▶ Milvus  (merchant vectors, optional)
                                                                └──────────────────── ─▶ Ollama  (embeddings + LLM, optional)
```

- **`app.py`** is one FastAPI process. Statement processing runs inside it as a `BackgroundTask`.
- **`admin-dashboard/`** is a BFF: no business logic, no datastore access. Every page calls the backend over HTTP from the server.
- **`frontend/`** is the Flutter client.
- MongoDB is the only hard dependency (it alone gates `/ready`). Milvus and Ollama degrade features, never the app.

## 2. The pipeline

`POST /statements/upload` validates the PDF (magic bytes, size, Google Pay signature, password), stores a `Statement` and a `Job`, answers **202**, and schedules `StatementService.process_statement`. The client polls `GET /jobs/{id}`.

| Stage | Class | File |
|---|---|---|
| Parse | `GooglePayStatementParser` | `statements/pdf_parser.py` |
| Categorize | `TransactionBuilder` → `RuleEngine` | `statements/transaction_builder.py`, `engines/rule_engine.py` |
| Persist (idempotent upsert on `user_id + reference_number`) | `TransactionRepository` | `repositories/` |
| Profile merchants | `BehaviorEngine` | `behaviour/`, `features/` |
| Embed profiles | `VectorStore` | `ai/vector_store.py` |
| Analytics | `StatementAnalyticsEngine` | `analytics/statement_analytics.py` |
| Insights + anomaly signals | `StatementInsightGenerator`, `AnomalyDetector` | `insights/`, `analytics/anomaly_detection.py` |
| Reconcile | `Reconciler` | `statements/reconciliation.py` |

**Reconciliation.** The statement prints its own Sent/Received totals. After parsing, the sums of the parsed debits and credits are compared with them (tolerance 0.01); `reconciliation_ok` records the result. A mismatch means a row was missed.

**Anomaly signals.** A debit more than 3 standard deviations from its merchant's mean (`behavior_patterns`) becomes a `WARNING` insight. A merchant with no baseline or zero variance is never flagged.

## 3. Grounded explanations (`ai/`)

`POST /v1/explain`: `ContextRetriever` (Milvus similarity → MongoDB behaviour profiles) → `Explainer` → `OllamaClient`.

- **No context, no LLM call.** With nothing retrieved, `Explainer` returns an error without touching Ollama.
- **Prompt-injection filtering.** `PromptGuard` strips injection phrases from the question *and* from retrieved context (merchant names come from uploaded PDFs, so they are untrusted).
- **Validated output.** The model's answer must parse as JSON with no suspicious keys and match `ExplanationOutput`.
- **Deterministic fallback.** If the LLM is down, times out, or fails validation, `DeterministicExplainer` answers from the same retrieved numbers (`generated_by: deterministic_fallback`).

## 4. Auth: three independent layers

| Layer | Header | Identifies | Code |
|---|---|---|---|
| Client app | `X-Velar-API-Key` | "the real app" (ships in the binary, extractable) | `core/security.py::validate_api_key` |
| End user | `Authorization: Bearer` | the user | `core/jwt_auth.py`, `routers/auth.py` |
| Operator | `X-Velar-Admin-Key` | gates `/admin/*` | `core/security.py::validate_admin_key` |

- Every router needs the API key; user routes also need a JWT; admin routes need the admin key *and* a JWT with the `admin` scope (re-checked against the stored role, so a demotion applies immediately).
- Access tokens are short-lived JWTs (15 min). Refresh tokens are opaque, stored only as SHA-256 hashes, **single-use**: each refresh revokes the presented token and issues a new pair. Replaying an already-rotated token revokes **every** session for that user.
- Passwords use Argon2id; unknown emails are verified against a dummy hash so timing doesn't reveal accounts. Failed logins are budgeted per (email, IP) and per email.
- The admin key never falls back to the client key. Unset, `/admin/*` answers 503.

## 5. Decisions not to "fix"

- **In-process jobs instead of a task queue.** Celery + Redis was tried (separate workers, redelivery, a beat scheduler) and removed. Trade-offs:
  - *In-process (current):* nothing extra to run or secure; uploads work on a laptop. Cost: a restart loses in-flight work, and the app must run as **one process per database**.
  - *Recovery:* on startup `fail_interrupted_jobs` marks every unfinished job and statement `FAILED`; the user re-uploads, which is idempotent.
  - *Task queue:* survives restarts and allows replicas, at the price of a broker, worker/beat processes and redelivery bugs (`claim_and_mark_running` exists so a job can never run twice).
  - *Upgrade trigger:* a second API replica, or jobs that must survive deploys. Swap `BackgroundTasks.add_task` in `routers/statements.py` for a queue; `StatementService` is unchanged.
  - Rate-limit counters are in-memory for the same reason.
- **Two keys, not one.** See §4.
- **No CORS unless `CORS_ORIGINS` is set.** Closed by default.
- **Blocking work stays off the event loop.** pdfplumber and pymilvus run via `asyncio.to_thread`.
- **Insights never come back empty because the LLM failed.** `StatementInsightGenerator` falls back to insights computed from persisted analytics.
- **`category_breakdown` includes Income.** Spending views must exclude it.
- **Periodicity counts distinct timestamps**, so re-uploaded statements don't look like perfectly regular payments.
- **The dashboard keeps every credential server-side** (`"server-only"` in `src/lib/backend.ts`, `session.ts`).

## 6. Ask before changing

- Anything that lets `/v1/explain` call the LLM without retrieved context.
- Auth: merging the key layers, token lifetimes, refresh rotation, the admin key fallback.
- Running more than one backend process against a database.
- Moving a credential into the admin dashboard's browser code.
