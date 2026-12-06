// Your Firebase project's settings come from desktop/.env.local, a file on your computer that Git ignores,
// so they never reach GitHub. Copy .env.example to .env.local, fill it in (FIREBASE.md), then rebuild.
// While the API key is empty, sync is switched off and the app works on this computer only.
const env = import.meta.env || {};

export const firebaseConfig = {
  apiKey: env.VITE_FIREBASE_API_KEY || '',
  authDomain: env.VITE_FIREBASE_AUTH_DOMAIN || '',
  projectId: env.VITE_FIREBASE_PROJECT_ID || '',
  storageBucket: env.VITE_FIREBASE_STORAGE_BUCKET || '',
  messagingSenderId: env.VITE_FIREBASE_MESSAGING_SENDER_ID || '',
  appId: env.VITE_FIREBASE_APP_ID || ''
};

// "Continue with Google" on desktop: a Google OAuth client of type "Desktop app", in the same Google Cloud
// project as Firebase (FIREBASE.md, step 5).
export const googleDesktopClient = {
  clientId: env.VITE_GOOGLE_DESKTOP_CLIENT_ID || '',
  clientSecret: env.VITE_GOOGLE_DESKTOP_CLIENT_SECRET || ''
};

// The port Slipbox listens on, on this computer only, for the link in a sign-in email.
export const EMAIL_LINK_PORT = 47835;
