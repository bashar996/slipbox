// Your Firebase project's settings. Fill these in from the Firebase console (see FIREBASE.md), then rebuild.
// They identify the project; they are not secrets (Firestore security rules protect the data).
// While apiKey is empty, sync is switched off and the app works on this computer only.
const firebaseConfig = {
  apiKey: "AIzaSyB7yWjAalcGUQB7VBfcXzwopvIifk4QsCA",
  authDomain: "slipbox-31294.firebaseapp.com",
  projectId: "slipbox-31294",
  storageBucket: "slipbox-31294.firebasestorage.app",
  messagingSenderId: "811423350813",
  appId: "1:811423350813:web:2bfa56dc24170fde1986f4",
  measurementId: "G-9LBVQCPVY6"
};

// "Continue with Google" on desktop: a Google OAuth client of type "Desktop app", in the same Google Cloud
// project as Firebase (FIREBASE.md, step 5). Google treats a desktop client's secret as public.
export const googleDesktopClient = {
  clientId: '',
  clientSecret: ''
};

// The port Slipbox listens on, on this computer only, for the link in a sign-in email.
export const EMAIL_LINK_PORT = 47835;
