# Cloud save: setting up Firebase

The game already has everything for cloud save (`scripts/autoload/cloud_save.gd`). It stays off
until `data/cloud.json` has a Firebase project in it. This is a one-time setup that only you
can do, because the project belongs to your Google account. Firebase's free (Spark) plan covers it.

## What players get

- **Guest first:** the game signs in silently as an anonymous guest. No login screen, nothing to type.
- Every 2 minutes, and whenever the game is put away, a copy of the notebook goes to the cloud.
- On start, if the cloud copy got further (furthest Line, then Editions, then Ink), it's loaded.
- Settings shows the cloud status, with **Back up now** and **Delete cloud save**. The stores
  require in-app account deletion.
- **Save codes work today, without the cloud:** Settings → Save code → copy it, then paste it on
  another device.

## Steps (about 10 minutes)

1. Go to https://console.firebase.google.com and click **Create a project**. Name it
   "The Last Doodle". You can turn Google Analytics off.
2. **Turn on guest sign-in:** Build → Authentication → Get started → Sign-in method →
   **Anonymous** → Enable → Save.
3. **Make the database:** Build → Firestore Database → Create database → pick a location near
   your players (e.g. `eur3` for Europe) → start in **production mode**.
4. **Set the rules,** so each player can only read and write their own save. In Firestore → Rules,
   replace everything with the following, then click **Publish**:

   ```
   rules_version = '2';
   service cloud.firestore {
     match /databases/{database}/documents {
       match /saves/{userId} {
         allow read, delete: if request.auth != null && request.auth.uid == userId;
         allow create, update: if request.auth != null && request.auth.uid == userId
           && request.resource.data.code is string && request.resource.data.code.size() < 900000;
       }
       // Hall of Fame: every signed-in player can read the board; each writes only their own row.
       match /scores/{userId} {
         allow read: if request.auth != null;
         allow delete: if request.auth != null && request.auth.uid == userId;
         allow create, update: if request.auth != null && request.auth.uid == userId
           && request.resource.data.keys().hasOnly(['name', 'best_line', 'edition', 'kills'])
           && request.resource.data.name is string && request.resource.data.name.size() <= 40
           && request.resource.data.best_line is int
           && request.resource.data.best_line >= 1 && request.resource.data.best_line <= 100000
           && request.resource.data.edition is int && request.resource.data.edition >= 1
           && request.resource.data.kills is int && request.resource.data.kills >= 0;
       }
     }
   }
   ```

5. **Get the two keys:** Project settings (gear icon) → General → Your apps → add a **Web app**
   (the `</>` icon), name it "web" and skip hosting. From the config it shows, copy `apiKey` and
   `projectId`.
6. Send me those two values, or put them in `data/cloud.json` yourself:

   ```json
   "firebase_api_key": "AIza...",
   "firebase_project_id": "the-last-doodle-xxxxx",
   ```

   These two values aren't secret. Every Firebase web game ships them inside the game; the rules
   from step 4 are what keep saves private.
7. **Optional, recommended later:** Authentication → Settings → **Authorized domains**, and API
   key restrictions in Google Cloud Console, once the game has a real web address.

## Later (not built yet)

- **Link Google / Apple sign-in** to the same guest account, so the cloud copy follows you to a new
  phone without a save code. On iPhone, Apple requires **Sign in with Apple** whenever any other
  social sign-in is offered. This needs the Apple Developer account and native sign-in plugins
  for the Android/iOS builds.
- Choosing between two saves when both changed (right now the one that got further wins).
