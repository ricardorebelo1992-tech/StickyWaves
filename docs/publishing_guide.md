# Publishing The Last Doodle: Android and iOS, step by step

This guide goes from "the game runs on my phone" to "anyone can download it from the store".

**Read this first:** store rules change often. The numbers here (fees, tester counts, API
levels) were right as of late 2025. Check the linked official pages before you rely on them.
Items marked **(check)** change most often.

What we already have:
- Android package name: `com.ricardo.thelastdoodle`.
- The Android export preset is 64-bit ARM, Android 7.0 or newer, portrait.
- The app icon and name are set.
- We have built debug APKs and installed one on a phone.

**What still has to be decided before release:** Ricardo hasn't yet chosen cloud save, accounts,
ads or the Bookshop. You can publish without them, but each one adds store paperwork when it's
added (see "Paperwork that depends on features" at the end).

---

## Part 1: Android (Google Play)

### What you need
| Thing | Cost | Notes |
|---|---|---|
| A Google account | free | Use one you'll keep forever: the app is tied to it. |
| Google Play Console developer account | **$25 once** | https://play.google.com/console/signup |
| ID verification | free | Google asks for a government ID, and for an organization a D-U-N-S number. It can take a few days. |
| A real Android phone | — | For testing. |
| A privacy policy web page | free | Required for every app, even one that collects nothing. A simple page on GitHub Pages is fine. |

**Personal or organization account?** A personal account is easier to open. But a new personal
account must run a **closed test with at least 12 testers for 14 days in a row** before it can
publish to everyone **(check)**. An organization account skips that, but needs a registered
business and a D-U-N-S number. For a solo first game, a personal account plus 12 friends as
testers is the usual path.
Rules: https://support.google.com/googleplay/android-developer/answer/14151465

### Step 1: Make the release signing key (do this once, and keep it forever)
1. Create an upload keystore. Run this in a terminal (`keytool` comes with Java/JDK):
   ```bash
   keytool -genkeypair -v -keystore thelastdoodle-upload.keystore -alias upload -keyalg RSA -keysize 2048 -validity 10000
   ```
2. Pick a strong password. **Back up the keystore file and the password in two safe places,
   such as a password manager and a USB stick.** Never commit it to GitHub.
3. With **Play App Signing** (the default), Google keeps the real app-signing key. Your keystore
   is only the "upload key". If you lose it, Google can reset it, but it takes time.

### Step 2: Set up the Godot export for the store
Google Play needs an **Android App Bundle (.aab)**, not an APK.
1. In Godot, choose **Project → Install Android Build Template…** (this adds an `android/` folder).
2. Under **Project → Export → Android**:
   - **Gradle Build → Use Gradle Build:** On. (Today it's Off in `export_presets.cfg`.)
   - **Gradle Build → Export Format:** `Export AAB`.
   - **Gradle Build → Target SDK:** Google requires a recent Android version. New apps and updates
     need API **35** (Android 15) since Aug 31 2025, and it goes up each year **(check)**.
     Godot 4.6's default is normally fine; set it explicitly if Play complains.
     https://developer.android.com/google/play/requirements/target-sdk
   - **Keystore → Release:** the path to your keystore, plus the alias `upload` and the password.
   - **Version → Code:** a whole number that **goes up by 1 on every upload** (1, 2, 3…).
     **Version → Name:** what players see, e.g. `1.0.0`.
   - **Architectures:** arm64-v8a is already on. Google requires 64-bit, so we're fine.
3. Click **Export Project**, untick **Export With Debug**, and save `TheLastDoodle.aab`.

### Step 3: Create the app in Play Console
1. Play Console → **Create app**.
   - Name: **The Last Doodle**.
   - Default language.
   - **Game**, **Free**.
   - Accept the declarations.
2. The **Dashboard** shows a checklist. Fill in every item:
   - **Privacy policy:** the URL of your policy page.
   - **App access:** "All functionality is available without special access", while there's no login.
   - **Ads:** "No, my app does not contain ads". Change this if rewarded ads are added later.
   - **Content rating:** a questionnaire (IARC). Cartoon fighting with no blood usually gets a low
     rating (Everyone / PEGI 7 range) **(check what you get)**.
   - **Target audience:** pick **13+** or older unless you want to aim at kids. Choosing under-13
     brings in the stricter Families policy and limits on ads.
   - **Data safety:** what data the app collects. Today it's nothing: the save is local only.
     Update it when cloud save, ads or analytics come in.
   - **Government apps / financial features / health:** No.
3. **Store listing:**
   - Short description: up to 80 characters.
   - Full description: up to 4000 characters.
   - App icon: 512×512 PNG.
   - **Feature graphic:** 1024×500.
   - At least 2 phone screenshots (portrait, e.g. 1080×1920).
   - Category: Action or Casual.
   - Contact email.

### Step 4: Internal test (minutes, up to 100 testers)
1. **Testing → Internal testing → Create release**, then upload the `.aab`.
2. Add testers by email, save, and roll out. Testers get an opt-in link and install from Play.
3. This is the quickest way to check the store build on real phones.

### Step 5: Closed test (needed for new personal accounts)
1. **Testing → Closed testing**: create a track, upload the same or a newer `.aab`, and add **at
   least 12 testers**, for example through a Google Group.
2. They must **opt in and keep it installed for 14 days in a row** **(check)**.
3. Fix what they report and upload new versions. Each new upload needs a higher Version Code.

### Step 6: Apply for production and release
1. After the 14 days, the Dashboard offers **Apply for production access**. You answer a few
   questions about the test.
2. Once that's approved: **Production → Create release**, upload the `.aab`, write release notes,
   and send it for **review**. Review takes from a few hours to a few days.
3. Tip: use a **staged rollout** (e.g. 20% of users first) so a bad bug doesn't hit everyone.

### Step 7: Updates
- Bump **Version Code** (+1) and usually the **Version Name**, export a new `.aab`, and upload it
  to the track you want.

---

## Part 2: iOS (Apple App Store)

### What you need
| Thing | Cost | Notes |
|---|---|---|
| **A Mac** with the latest **Xcode** | — | Godot exports an Xcode project; only Xcode on macOS can build and upload it. No Mac? Rent one in the cloud (e.g. MacinCloud), or build on a CI service with macOS machines (GitHub Actions macOS runners, Codemagic). |
| **Apple Developer Program** | **$99 per year** | https://developer.apple.com/programs/ As an individual, the seller name is your own name. As an organization it's the company name, and you need a D-U-N-S number. |
| An iPhone | — | For testing (TestFlight). |
| A privacy policy URL | free | Required. |

### Step 1: Register the app with Apple
1. https://developer.apple.com/account → **Certificates, IDs & Profiles → Identifiers** → create
   an **App ID**. Use the same bundle ID style as Android: `com.ricardo.thelastdoodle`.
2. https://appstoreconnect.apple.com → **My Apps → +** → New App:
   - platform iOS
   - name **The Last Doodle**
   - the bundle ID you just made
   - a SKU (any text, e.g. `thelastdoodle`)

### Step 2: Export from Godot
1. In Godot, **Project → Export → Add… → iOS**. Then set:
   - **App Store Team ID:** found in your Apple developer account (10 characters).
   - **Bundle Identifier:** `com.ricardo.thelastdoodle`.
   - **Version / Short Version:** e.g. `1` and `1.0.0`. The build number must go up with every upload.
   - **Icons:** the 1024×1024 App Store icon (no transparency) and the other sizes.
   - **Orientation:** portrait only.
   - **Privacy:** Apple requires a privacy manifest. Godot 4.3+ writes one from the export
     options; fill in what the app collects (nothing yet) **(check)**.
2. Export. Godot produces an **Xcode project** (`.xcodeproj`).

### Step 3: Build and upload with Xcode (on the Mac)
1. Open the `.xcodeproj` in Xcode.
2. **Signing & Capabilities:** turn on **Automatically manage signing** and pick your team. Xcode
   makes the certificates for you.
3. Plug in the iPhone and press Run, to check it works on a real device.
4. Choose **Product → Archive**. When it finishes, the Organizer window opens → **Distribute
   App → App Store Connect → Upload**.

### Step 4: TestFlight (beta testing)
1. In App Store Connect → your app → **TestFlight**. The uploaded build appears after processing.
2. **Internal testers:** up to 100 people on your team. No review needed.
3. **External testers:** up to 10,000 people by email or a public link. The first build needs a
   short beta review.

### Step 5: The App Store page and review
1. **App Information:**
   - Category: Games → Action/Casual.
   - **Age rating** questionnaire.
   - Privacy policy URL.
2. **App Privacy** ("nutrition label"): declare the data collected. Today that's none. Update it
   when cloud save, ads or analytics are added.
3. **Screenshots:** iPhone sizes are required (currently the 6.9" or 6.5" display set), plus iPad
   if the app runs on iPad. Simplest: set the export to **iPhone only** at first **(check)**.
4. Description, keywords (100 characters), support URL, and promo text.
5. Pick the build, then **Add for Review → Submit**. Review usually takes 1–3 days. Common
   rejections: crashes, broken links, or a login with no way to delete the account.
6. After approval: release it right away, or on a date you choose.

### Step 6: Updates
- Raise the build number, export, archive, upload, and submit the new version for review.

---

## Paperwork that depends on features (later)
| Feature | Android | iOS |
|---|---|---|
| **Accounts / cloud save** | Update Data safety. **In-app account deletion** is required, plus a web link to delete it. | **Account deletion inside the app** is required. If you offer Google sign-in, you must usually also offer **Sign in with Apple** (guideline 4.8) **(check)**. |
| **Rewarded ads (AdMob)** | Ads declaration = Yes. Data safety lists the ad SDK data. A GDPR consent screen for the EU/UK (Google UMP). | App Privacy lists ad data. Show the **App Tracking Transparency** prompt before ads use tracking. A GDPR consent screen. |
| **In-app purchases** | Google Play Billing. A merchant account (payments profile) for payouts and taxes. | StoreKit. The **Paid Apps agreement**, plus bank and tax forms in App Store Connect. |
| **Leaderboard (Hall of Fame)** | Mention in Data safety what's shown publicly (nickname, score). | The same in App Privacy. Let players pick a nickname; don't show real names by default. |

## Quick checklist
- [ ] Privacy policy page online
- [ ] Android: Play Console account ($25), upload keystore made and backed up
- [ ] Android: Gradle build on, AAB export, Target SDK checked, Version Code goes up each upload
- [ ] Android: internal test → closed test (12 testers × 14 days) → production
- [ ] iOS: Apple Developer ($99/yr), a Mac or cloud Mac, App ID + App Store Connect app
- [ ] iOS: Godot iOS export → Xcode archive → TestFlight → review
- [ ] Store art: 512 icon (Android), 1024 icon (iOS), feature graphic, screenshots
