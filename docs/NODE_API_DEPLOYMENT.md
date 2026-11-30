# TIN LAB Node API service

This container runs the existing Express API in `server.ts`. It is separate from the Cloudflare Worker and is required for document upload, Google Drive library, question parsing, AI generation and draft APIs.

## Deploy on Render

Create a **Web Service** from the GitHub repository and select the branch `fix/restore-document-processing-api`. Choose **Docker** as the runtime and the **Free** instance if available. Render supplies the `PORT` environment variable; the server listens on `0.0.0.0:$PORT`.

## Runtime environment

Add these values in Render's Environment settings. Never commit secrets:

- `DATABASE_URL`: the same Neon PostgreSQL connection string configured as the Cloudflare Worker's `DATABASE_URL`. The Node API uses the same Drizzle schema as the Worker.
- `GEMINI_API_KEY`: Gemini Developer API key for document AI.
- `FIREBASE_SERVICE_ACCOUNT_JSON`: the complete JSON contents of a Firebase Admin SDK service-account key for the same Firebase project as `firebase-applet-config.json`. Create it in Firebase Console > Project settings > Service accounts > Generate new private key. Store it only as a Render secret; never upload it to GitHub or share it in chat.
- `DRIVE_STORAGE_ACCOUNT_EMAIL`: optional; set this only if the Google Drive storage identity is intentionally different from the configured default.

The Firebase Admin SDK uses `FIREBASE_SERVICE_ACCOUNT_JSON` on Render. On Google Cloud, Application Default Credentials remain the fallback when that variable is absent.

The Node API and Worker import the same Drizzle schema from `src/db/schema.ts`; run the existing Neon migration before using either service. Prefer `DATABASE_URL` so document metadata, question drafts, and exam data stay in the same database.

## Connect Cloudflare Worker

After deploying this container at an HTTPS origin, set the Cloudflare Worker secret:

- `BACKEND_ORIGIN`: origin only, e.g. `https://your-node-api.onrender.com` (no path)

Then check the Worker `GET /api/health` response for `documentApiBackendConfigured: true` and `documentApiBackendConnected: true`.

Before exposing document processing to students or teachers, test authenticated upload, DOCX/PDF parsing, separate answer-file matching, AI generation, draft save/list, preview and download.

## Important

This is a deployment package, not a deployed service. Hosting, PostgreSQL network access, secrets and end-to-end tests still need to be configured in Render. Render Free services may spin down when idle, so the first request after inactivity can be delayed.
