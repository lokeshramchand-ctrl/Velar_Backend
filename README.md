<div align="center">

![Velar](/assets/banner.png)

**Google Pay statements, parsed, checked and explained.**

</div>

---

Upload a Google Pay statement PDF. Velar parses every transaction, categorizes it, and **reconciles the result against the Sent/Received totals printed on the statement**, so a missed row shows up instead of silently skewing the numbers. It then derives per-statement analytics, recurring-payment and anomaly signals, and answers "why was this categorized this way?" from retrieved merchant history only.

```mermaid
flowchart LR
    App[Flutter app] -->|API key + JWT| API[FastAPI]
    Admin[Admin dashboard - BFF] -->|API key + admin key + JWT| API
    API --> Mongo[(MongoDB)]
    API --> Milvus[(Milvus)]
    API --> Ollama[[Ollama]]
```

| Part | Path | Role |
|---|---|---|
| Backend | `backend/` | Auth, statement pipeline, analytics, grounded explanations |
| Mobile app | `frontend/` | Upload, overview, signals, activity |
Defaults to the deployed backend; pass `--dart-define=VELAR_API_BASE_URL=http://10.0.2.2:8000/` (emulator) or your LAN address to target a backend on your own machine.

## What it does

- **Parse and reconcile.** `POST /statements/upload` answers 202 with a job; the pipeline parses, categorizes, upserts idempotently (re-uploads and overlapping statements don't duplicate), and sets `reconciliation_ok`.
- **Anomaly signals.** A warning for any payment more than 3 standard deviations from that merchant's norm.
- **Grounded `/v1/explain`.** Retrieves the merchant's behaviour profile from Milvus + MongoDB. With nothing retrieved it refuses without calling the LLM; prompt-injection text is filtered from the question and the context; the answer is schema-validated; if the LLM fails it answers deterministically from the same numbers.
- **Auth.** Client API key + short-lived JWT + single-use rotating refresh tokens (replaying a rotated token revokes every session); a separate admin key for operator routes.

## Run it

```bash
cd backend
cp .env.example .env            # set VELAR_API_KEY and JWT_SECRET_KEY
docker compose up --build       # MongoDB, Milvus, Ollama and the API on :9850
```

or without Docker: `pip install -r requirements.txt && uvicorn app:app --reload` (needs a MongoDB; Milvus and Ollama are optional). First admin: `python scripts/create_admin.py you@example.com`.

```bash
ENFORCE_HTTPS=false ADMIN_API_KEY= MONGODB_DB_NAME=velar_test pytest test_api.py -v   # real MongoDB
```

Design decisions and trade-offs (why jobs run in-process rather than on a task queue, the three auth layers): [ARCHITECTURE.md](./ARCHITECTURE.md). Product scope: [PRD.md](./PRD.md). Mobile UI rules: [DESIGN_SYSTEM.md](./DESIGN_SYSTEM.md).
