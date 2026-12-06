# Setting up sync (Firebase)

Sync keeps your slip-box the same on every computer you sign in on. It needs a Firebase project of your own; the free plan is plenty. Until it's set up, Slipbox works as before, on one computer.

It takes about 15 minutes. You'll end up with a few values to paste into `src/sync/config.js`. They identify your project; they aren't passwords, and the security rules below are what keep the notes private.

## 1. Create the project

1. Go to <https://console.firebase.google.com> and sign in with your Google account.
2. Click **Create a project** (or **Add project**), name it `Slipbox`, and continue. You can turn Google Analytics off.

## 2. Register the app and copy its settings

1. In the project, click the gear icon → **Project settings** → **General**.
2. Under **Your apps**, click the **`</>`** (Web) icon. Name it `Slipbox desktop`. Leave Hosting unticked. Click **Register app**.
3. You'll see a block like `const firebaseConfig = { apiKey: "…", authDomain: "…", … }`. Copy those values into `firebaseConfig` in `src/sync/config.js`.

## 3. Switch on the three ways to sign in

1. Left menu: **Build → Authentication → Get started**.
2. Under **Sign-in method**:
   - **Email/Password**: enable it, *and* turn on **Email link (passwordless sign-in)** in the same panel. Save.
   - **Google**: enable it, pick your email as the support email. Save.
3. Under **Settings → Authorized domains**, make sure `localhost` is listed (it is by default). The sign-in email's link comes back to Slipbox through it.

## 4. Create the database and protect it

1. Left menu: **Build → Firestore Database → Create database**.
2. Choose a location near you, then **Start in production mode**.
3. Open the **Rules** tab, replace everything with the contents of [`firebase/firestore.rules`](firebase/firestore.rules), and click **Publish**. These rules let each person read and write only their own slip-box.

## 5. Let "Continue with Google" work on the desktop

Google doesn't allow its sign-in page inside apps, so Slipbox opens your normal browser for it. That needs one more ID:

1. Go to <https://console.cloud.google.com/apis/credentials> and pick the **same project** at the top. Firebase created it.
2. If asked to configure the **OAuth consent screen** first: choose **External**, app name `Slipbox`, your email for both email fields, and save. Under **Audience** (or **Test users**), add your own Google address. While the app is in "Testing", only the accounts you list can use Google sign-in.
3. Back on **Credentials**: **Create credentials → OAuth client ID → Application type: Desktop app**, name it `Slipbox desktop`, **Create**.
4. Copy the **Client ID** and **Client secret** into `googleDesktopClient` in `src/sync/config.js`. For desktop apps, Google treats this secret as public.

Skip this step if you only want email sign-in: the Google button stays hidden until the Client ID is filled in.

## 6. Build and install

```bash
cd desktop
npm install
npm run dist      # then install from release/
```

Open **Settings → Account & sync** and sign in. Do the same on each computer, with the same account.

## How it behaves

- **First sign-in on a computer:**
  - If the account's cloud copy is empty, this computer's notes are uploaded.
  - If this computer is empty, it downloads the cloud copy.
  - If both have notes, they're combined, and a copy of this computer's box as it was is kept as `slipbox.before-sync-<date>.json` in the data folder.
- **After that:** every change syncs within a second or so. Offline changes wait and sync when you're back online.
- **When two computers change the same note,** the most recent edit wins. Different notes never overwrite each other.
- **Two computers filing a note behind the same note while offline** would both pick the same ID. When they meet, the note on this computer moves to the next free ID (with its links, index entries and project places), and you get a message. Nothing is lost.
- **Signing out** keeps the notes on that computer. **Delete all notes** deletes them on every computer signed in to the account.
- **The email-link sign-in:** the link in the email opens `http://localhost:47835` on your computer, where Slipbox is listening. Open it on the same computer, with Slipbox running. If that doesn't work, paste the link into Settings instead.

## Where the data lives

`users/{your uid}/notes/{id}`, and likewise `fleeting`, `sources`, `lit`, `index` and `projects`: one Firestore document per item. A future iOS or web version can read the same data.

## Testing without a real project

`npm run test:sync` runs two copies of the app against Firebase's local emulators, using every sign-in method. It needs Java 11+. `npm run test:unit` checks the merge rules on their own.
