import { getApp, getApps, initializeApp, cert, applicationDefault } from 'firebase-admin/app'
import { getAuth } from 'firebase-admin/auth'
import firebaseConfig from '../../firebase-applet-config.json' with { type: 'json' }

// Render and other non-Google hosts do not provide Google Application Default
// Credentials automatically. Supply the service account JSON as a server secret.
// Keep ADC as the fallback for Google Cloud environments.
function getFirebaseAdminCredential() {
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT_JSON?.trim()
  if (!raw) return applicationDefault()

  let serviceAccount: Record<string, unknown>
  try {
    serviceAccount = JSON.parse(raw) as Record<string, unknown>
  } catch {
    throw new Error('FIREBASE_SERVICE_ACCOUNT_JSON không phải JSON hợp lệ.')
  }

  if (
    typeof serviceAccount.project_id !== 'string' ||
    typeof serviceAccount.client_email !== 'string' ||
    typeof serviceAccount.private_key !== 'string'
  ) {
    throw new Error('FIREBASE_SERVICE_ACCOUNT_JSON thiếu project_id, client_email hoặc private_key.')
  }

  return cert(serviceAccount as Parameters<typeof cert>[0])
}

const app = getApps().length
  ? getApp()
  : initializeApp({
      projectId: firebaseConfig.projectId,
      credential: getFirebaseAdminCredential(),
    })

export const adminAuth = getAuth(app)
