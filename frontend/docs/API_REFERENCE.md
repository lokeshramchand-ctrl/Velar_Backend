# Velar Backend API Reference (for Flutter/Dart client)

Extracted from the FastAPI backend source (`app.py`, `core/*.py`, `routers/*.py`). This is the contract the Dart networking/repository layer is generated against.

## 0. Conventions

**Base path**: no global prefix; routers mount their own prefixes (`/auth`, `/users`, `/v1`, `/statements`, `/jobs`). Unauthenticated system routes (`/live`, `/ready`, `/health`) sit at root.

**Two-layer auth, every non-system route requires layer 1 at minimum:**
1. **API key (all routers, always)**: header `X-Velar-API-Key: <key>` — validated in `core/security.py::validate_api_key` against `settings.VELAR_API_KEY` via `secrets.compare_digest`. Not a per-user credential; authenticates the calling application only. There is no client-facing endpoint to obtain this key — it's a static value the mobile app ships/configures with.
2. **JWT bearer (per-endpoint, additive)**: header `Authorization: Bearer <access_token>` — validated in `core/jwt_auth.py::get_current_user`. Obtained from `POST /auth/login` or `POST /auth/refresh`.

Order matters for error precedence: the router-level API-key dependency runs before any handler-level JWT dependency — a request with a bad JWT but no/bad API key gets the API-key error, not a JWT error.

**Standard error envelope** (`core/error_handlers.py`):

```jsonc
// HTTPException (404, 401, 403, 409, etc.)
{ "error": { "detail": "<string>", "request_id": "<string>" } }

// 422 request validation (Pydantic)
{ "error": { "detail": "Request validation failed.", "errors": [{ "loc": ["body","field"], "msg": "...", "type": "..." }], "request_id": "<string>" } }

// 500 unhandled exception
{ "error": { "detail": "An unexpected error occurred. Contact support with this request_id.", "request_id": "<string>" } }
```

Every response carries `X-Request-ID`.

**Two exceptions that do NOT use the standard envelope:**
- **413 fast-path** (`Content-Length` header exceeds `MAX_REQUEST_BODY_BYTES`, 15MB default): `{ "error": "payload_too_large", "detail": "Request body exceeds the maximum allowed size." }`. (The slower streaming-counter 413 path *does* use the standard envelope — a 413 can arrive in either shape.)
- **429 rate limit** (slowapi default): `{ "error": "Rate limit exceeded: <limit string>" }`, headers `X-RateLimit-Limit`, `X-RateLimit-Remaining`, `X-RateLimit-Reset`, `Retry-After`.

Global default rate limit: **1000/day, 100/minute** per IP unless a handler overrides it (noted per-endpoint below).

**Pagination** (`core/pagination.py`), every list endpoint:
- Query: `page` (default 1), `page_size` (default 20, max 100).
- Response envelope: `{ items: [...], page, page_size, total, total_pages }`.
- `sort_order`: `"asc"` | `"desc"` (default `"desc"`; anything else resolves to desc).

**Client-relevant config** (`core/config.py`):
- `JWT_ACCESS_TOKEN_EXPIRE_MINUTES` = 15
- `JWT_REFRESH_TOKEN_EXPIRE_DAYS` = 30
- `MAX_STATEMENT_PDF_BYTES` = 10,000,000 (10MB)
- `MAX_REQUEST_BODY_BYTES` = 15,000,000 (15MB)

---

## 1. Auth — `/auth` (API key only)

### `POST /auth/register` (5/min)
Body: `{ email: string, password: string(8-128) }` → `201 UserPublic { id, email, full_name: string|null, is_active, created_at }`. Errors: `409` email taken, `422` validation. Doesn't sign in: call `/auth/login` next.

### `POST /auth/login` (10/min)
Body: `{ email: string, password: string(1-128) }` → `200 TokenResponse { access_token, refresh_token, token_type: "bearer", expires_in: int }`. Errors: `401` bad credentials, `403` detail `Account is disabled` or `Email address is not verified` (route to code entry; a fresh code was just emailed), `429` too many failures for this email.

### `POST /auth/refresh` (20/min)
Body: `{ refresh_token: string(1-1024) }` → `200 TokenResponse`. Refresh tokens are single-use/rotating. Errors: `401` invalid/expired/**reused** token (reuse revokes ALL sessions server-side — force full re-login on this error, don't just retry).

### `POST /auth/logout` (20/min)
API key only (works even with an expired access token). Body: `{ refresh_token: string(1-1024) }` → `204`. Idempotent, unknown token = silent no-op.

---

## 2. Users — `/users` (API key + JWT)

### `GET /users/me` → `200 UserPublic`
### `PATCH /users/me`
Body: `{ full_name: string(1-200)|null }` (email not editable here) → `200 UserPublic`.

---

## 3. Statements — `/statements` (API key + JWT)

### `POST /statements/upload` (10/min)
multipart/form-data: `file` (binary, must end `.pdf`, required), `password` (string, optional — only for encrypted GPay PDFs).
Returns immediately; processing happens in background — client polls `GET /jobs/{job_id}`.
→ `202 StatementUploadResponse { statement_id, job_id, status: "PENDING"|"PROCESSING"|"COMPLETED"|"FAILED" }` (will be `PENDING`).
Errors:
- `422` — not `.pdf`, corrupted, password required/wrong, or not a recognized GPay format (all four share one 422 shape — branch on `detail` text if needed, e.g. to re-prompt for password).
- `413` — exceeds `MAX_STATEMENT_PDF_BYTES` (10MB) — uses the **standard envelope** (this check is app-level, not the middleware fast-path).

### `GET /statements`
Query: `page`, `page_size`, `processing_status` (optional enum filter), `sort_by` (default `uploaded_at`), `sort_order`.
→ `200 { items: StatementResponse[], page, page_size, total, total_pages }`.

**`StatementResponse`** (same shape for list items and `GET /statements/{id}`):
```
id: string
original_filename: string
file_size_bytes: int
page_count: int|null
period_start: string (YYYY-MM-DD)
period_end: string (YYYY-MM-DD)
declared_sent_amount: number|null
declared_received_amount: number|null
computed_sent_amount: number|null
computed_received_amount: number|null
reconciliation_ok: boolean|null
transaction_count: int
processing_status: "PENDING"|"PROCESSING"|"COMPLETED"|"FAILED"
current_job_id: string|null
error_message: string|null
analytics_version: string
uploaded_at: string (ISO datetime)
processing_completed_at: string|null
processing_duration_ms: int|null
```

### `GET /statements/{id}` → `200 StatementResponse`. `404` if missing/not owned (indistinguishable, deliberate).
### `DELETE /statements/{id}` → `204`. Cascades to transactions, job history, stored PDF. `404` same semantics.

### `GET /statements/{id}/transactions`
Query: `page`, `page_size`, `category`, `transaction_type` (`DEBIT`|`CREDIT`), `merchant` (substring, case-insensitive), `start_date`/`end_date` (ISO date, **not pre-validated** — send strict `YYYY-MM-DD` or risk a 500), `sort_by` (default `timestamp`), `sort_order`.
→ `200 { items: TransactionResponse[], page, page_size, total, total_pages }`.

**`TransactionResponse`**:
```
id: string
statement_id: string|null
timestamp: string (ISO datetime)
merchant: string|null
category: string|null
amount: number
transaction_type: "DEBIT"|"CREDIT"
status: "SUCCESS"|"FAILED"|"PENDING"
counterparty_raw: string|null
reference_number: string|null   // UPI transaction ID
bank: string|null
account_last4: string|null
payment_method: string          // e.g. "UPI"
```

### `GET /statements/{id}/analytics` → `200 StatementAnalyticsResponse`
```
statement_id: string
total_spend: number
total_income: number
net: number
average_transaction_value: number
transaction_count: int
failed_transaction_count: int
category_breakdown: { category: string, total_amount: number, count: int }[]
top_merchants: { merchant: string, total_amount: number, count: int }[]
daily_trend: { date: string, total_amount: number, count: int }[]
recurring_payments: { merchant: string, estimated_monthly_cost: number, periodicity_score: number, occurrences: int }[]
generated_at: string (ISO datetime)
```
Errors: `404`; `409` if statement not yet `COMPLETED` (message includes job id to poll).

### `GET /statements/{id}/insights` → `200 StatementInsightsResponse`
```
statement_id: string
insights: { type: string, message: string, severity: "INFO"|"POSITIVE"|"WARNING" }[]
```
Same `404`/`409` semantics as `/analytics`.

---

## 4. Jobs — `/jobs` (API key + JWT)

### `GET /jobs/{job_id}` → `200 JobResponse`
```
id: string
job_type: "STATEMENT_PROCESSING"
resource_type: string            // e.g. "statement"
resource_id: string
status: "QUEUED"|"RUNNING"|"COMPLETED"|"FAILED"
stage: string|null               // free text ("parsing","categorizing","generating_insights"...) - not an enum, don't hardcode a switch
progress_percent: int (0-100)
error_message: string|null
created_at: string
started_at: string|null
completed_at: string|null
```
`404` if missing/not owned. **No push/webhook** — client must poll after upload until `COMPLETED`/`FAILED`.

---

## 5. Explanations — `/v1/explain` (API key + JWT, 20/min)

### `POST /v1/explain`
Body: `{ transaction_text: string(1-2000), target_question?: string(<=500) }` → `200 { query, result }`. `result` is one of:
- `{ explanation, confidence_in_explanation: "HIGH"|"MEDIUM"|"LOW", primary_data_source, generated_by: "llm"|"deterministic_fallback" }`
- `{ error: string }` when no merchant history could be retrieved (the LLM is never called in that case).

## 6. System (unauthenticated)

- `GET /live` → `200 { status: "alive" }`
- `GET /ready` -> `200 { status: "ready" }` or `503 { status: "not_ready" }` (gated only on MongoDB)
- `GET /health` -> `200 { status: "healthy"|"degraded", services: { mongodb, milvus, ollama: "connected"|"disconnected"|"error" } }`
