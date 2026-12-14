# CLAUDE.md

Guidance for Claude Code (claude.ai/code) in this repository.

## Repository shape

```
backend/            FastAPI (app.py): one process, MongoDB + Milvus + Ollama
admin-dashboard/    Next.js BFF (server-only) for operators
frontend/           Flutter mobile client
```

Read `ARCHITECTURE.md` before any cross-cutting change: it holds the non-obvious decisions (in-process jobs vs a task queue, the three auth layers, the grounded-explain guarantee) and what to ask about first. `PRD.md` says what ships. `DESIGN_SYSTEM.md` is the mobile UI's tokens and rules.

## Commands

```bash
# Backend (run from backend/)
python -m venv .venv && source .venv/bin/activate      # Windows: .venv\Scripts\activate
pip install -r requirements.txt
cp .env.example .env                                   # then fill in the keys
uvicorn app:app --reload --port 8000                   # needs MongoDB; Milvus/Ollama are optional
docker compose up --build                              # whole stack
ENFORCE_HTTPS=false ADMIN_API_KEY= MONGODB_DB_NAME=velar_test pytest test_api.py -v   # real MongoDB, nothing mocked
ruff check .

# Admin dashboard (admin-dashboard/): npm install && npm run dev | build | lint
# Frontend (frontend/): flutter pub get && flutter analyze && flutter test
```

`pytest` needs a live MongoDB at `$MONGODB_URI`. Without Docker, `pip install pymongo-inmemory` runs a real `mongod`. Run tests with `ADMIN_API_KEY` unset, as CI does. TestClient runs `BackgroundTasks` to completion, so an upload test sees a finished statement. Milvus and Ollama are not needed: `/v1/explain` tests stub those two edges.

The app fails at startup if a required setting is missing (`core/config.py`). `VELAR_API_KEY` in a real `.env` must not be a placeholder: it is public in the app binary by design, so it never gates an operator route.

## Backend layout

| Responsibility | Lives in |
|---|---|
| HTTP, thin: parse, delegate, return | `routers/` |
| Upload to analytics pipeline | `statements/` (`StatementService`, `TransactionBuilder`, `Reconciler`, `GooglePayStatementParser`) |
| Categorization rules | `engines/rule_engine.py`, `merchant_aliases.json` |
| Merchant behaviour, features | `behaviour/`, `features/` |
| Analytics, anomaly signals, insights | `analytics/`, `insights/` |
| Ollama, Milvus, prompt safety, grounded explain | `ai/` (`OllamaClient`, `VectorStore`, `PromptGuard`, `Explainer`) |
| Persistence | `database/mongo.py`, `repositories/` |
| Auth, middleware, limits | `core/` |

Services are classes that take their collaborators in `__init__`, with one module-level instance at the bottom of the file (`statement_service = StatementService(...)`), so tests can swap the network edges.

## Hard invariants

- `POST /v1/explain` never calls Ollama without retrieved context (`Explainer.explain`).
- Two keys, never one: `X-Velar-API-Key` (client, extractable) and `X-Velar-Admin-Key` (operator). The admin key never falls back to the client key.
- One backend process per database: startup fails every unfinished job (`StatementService.fail_interrupted_jobs`).
- No blocking work on the event loop: PDF parsing and pymilvus go through `asyncio.to_thread`.
- Spending views exclude `Income` from `category_breakdown`.
- No credential reaches the admin dashboard's browser (`"server-only"` in `src/lib/backend.ts`, `session.ts`).
- No CORS middleware unless `CORS_ORIGINS` is set.

## Admin dashboard

A BFF, not a second backend. `src/lib/backend.ts` attaches credentials server-side, `src/lib/dal.ts::requireAdminSession()` is the per-request check, `src/proxy.ts` refreshes the access token. Client components never call the backend. See `admin-dashboard/CLAUDE.md`.

## Frontend

Feature-first Clean Architecture under `lib/features/<feature>/{data,domain,presentation}`, classic Riverpod (no `@riverpod` codegen: unresolved `riverpod_generator`/`analyzer` conflict). See `frontend/CLAUDE.md`.
