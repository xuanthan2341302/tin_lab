# TIN LAB Node API service

This container runs the existing Express API in `server.ts`. It is separate from the Cloudflare Worker and is required for document upload, Google Drive library, question parsing, AI generation and draft APIs.

## Build and run

- Build: `docker build -t tin-lab-node-api .`
- Run: `docker run --rm -p 8080:8080 --env-file .env tin-lab-node-api`
- Health check: `GET /api/health`

The container listens on `0.0.0.0:$PORT` (default 8080).

## Runtime environment

Configure these in the container host's secret/environment settings; never commit their values:

- `DATABASE_URL`: recommended; the same Neon PostgreSQL connection string configured as the Cloudflare Worker's `DATABASE_URL`. The Node API uses the same Drizzle schema as the Worker.
- Alternatively, `SQL_HOST`, `SQL_DB_NAME`, `SQL_USER`, and `SQL_PASSWORD` for a direct PostgreSQL / Cloud SQL connection (legacy mode).
- `GEMINI_API_KEY`: Gemini Developer API key for document AI
- `DRIVE_STORAGE_ACCOUNT_EMAIL`: optional, used for Google Drive storage identity

The Node API and Worker import the same Drizzle schema from `src/db/schema.ts`; run the existing Neon migration before using either service. Prefer `DATABASE_URL` so document metadata, question drafts, and exam data stay in the same database. If using Cloud Run, attach a Google service account with the required Firebase Admin permissions. The app initializes Firebase Admin with Application Default Credentials, so do not place a service-account private key in the repository.

## Connect Cloudflare Worker

After deploying this container at an HTTPS origin, set the Cloudflare Worker secret:

- `BACKEND_ORIGIN`: origin only, e.g. `https://your-node-api.example.com` (no path)

Then check the Worker `GET /api/health` response for `documentApiBackendConfigured: true` and `documentApiBackendConnected: true`.

Before exposing document processing to teachers, test authenticated Drive status, file upload, DOCX/PDF parsing, separate answer-file matching, AI generation, draft save/list, preview and download. Do not merge the Worker bridge or rely on it in production until these pass.

## Important

This is a deployment package, not a deployed service. Hosting, PostgreSQL network access, secrets and end-to-end tests still need to be configured in the chosen runtime.
