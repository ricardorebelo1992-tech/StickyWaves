# Monetization setup: Google Play Billing, AdMob rewarded ads, web build

How to turn the Bookshop (`scripts/autoload/store.gd`) and the optional rewarded ads
(`scripts/autoload/ads.gd`) from **test mode** into real Google Play purchases and real AdMob ads,
without breaking the contracts other code already relies on.

Researched in December 2026. Store rules and plugin versions change often: items marked
**(check)** are the ones to re-verify before relying on them. Source links are inline.

**The owner's rules (they win over anything below):**
- The game is free forever and fully playable without paying or watching anything.
- Purchases are **looks only**: Supporter Pack 4.99 €, Doodle Studio Pro 2.99 €, Ink Colours
  1.99 €, outfits 0.99 € each, and a 1.99 € tip.
- Ads are **optional rewarded ads only**, at most 5 a day (`data/cosmetics.json` → `ads.daily_cap`).
  Never forced, no banners, no interstitials, no app-open ads, never during a fight.
- No premium currency, never sell gems, no loot boxes or random paid items.

---

## 0. Summary: what to install

| Need | Pick | Version (Dec 2026) | Why |
|---|---|---|---|
| Android purchases | **GodotGooglePlayBilling** (official, `godot-sdk-integrations`) | **3.2.0** (16 Mar 2026), Godot 4.2+, uses **Play Billing Library 8.3.0** | Official, MIT licensed, Android plugin v2 format (works with Godot 4.6 editor plugins), signal-based API. [Asset Library](https://godotengine.org/asset-library/asset/4137), [docs](https://godot-sdk-integrations.github.io/godot-google-play-billing/) |
| Rewarded ads + consent | **Poing Studios AdMob plugin** | **v5.1.0** (14 Sep 2026), Godot 4.2+, ships Android templates for Godot 4.6.0 / 4.6.1 / 4.6.2 | Most used and actively maintained; rewarded ads **and** the Google UMP consent SDK in one plugin; Android + iOS. [Asset Library](https://godotengine.org/asset-library/asset/2063), [GitHub](https://github.com/poingstudios/godot-admob-plugin) |
| Web build | **No billing, no ads** | — | Show "Available in the Android app". See section 3. |

**Billing Library version Google requires:** every Play Billing Library version is supported for
two years. **Version 7 stopped being accepted for new apps and updates on 31 Aug 2026**
(extensions ran until 1 Nov 2026). Version 8 is accepted until 31 Aug 2027, version 9 until
31 Aug 2028 ([deprecation FAQ](https://developer.android.com/google/play/billing/deprecation-faq)).
The plugin's 3.2.0 release pulls in `com.android.billingclient:billing-ktx:8.3.0` (seen in its
`export_plugin.gd`), so it **meets the rule until Aug 2027**. The newest Google release is 9.2.1
(8 Dec 2026, [release notes](https://developer.android.com/google/play/billing/release-notes)).
Plan a plugin update during 2027.

**Other AdMob options looked at:**
- `cengiz-pz` "Android Admob Plugin" v6.0 (Feb 2026), now hosted under `godot-sdk-integrations/godot-admob`
  ([Asset Library](https://godotengine.org/asset-library/asset/2548)). A good fallback, but its
  Android and iOS parts are separate downloads.
- "AdMob" by thunderplugins v1.0.0 (Nov 2025). New and little used.

Poing is the pick: one plugin for both platforms, UMP built in, and it already has templates
for Godot 4.6.

**Target SDK:** Since 31 Aug 2026, new apps and updates must target **Android 16 (API 36)**
([target SDK requirements](https://developer.android.com/google/play/requirements/target-sdk)).
`docs/publishing_guide.md` still says API 35; that is now out of date.

---

## 1. Google Play Billing in Godot 4.6

### 1.1 Install it in this project
Today `export_presets.cfg` has `gradle_build/use_gradle_build=false`. Android plugins need a
Gradle build, and the Play Store needs one anyway for the `.aab`.

1. **Project → Install Android Build Template…** This creates `android/`, which is already in
   `.gitignore`.
2. Download `GodotGooglePlayBilling.zip` from the 3.2.0 release. Use the AssetLib tab in the
   editor (search "Godot Google Play Billing", keep **Ignore asset root** unchecked), or download
   it manually. You should end up with:
   ```
   addons/GodotGooglePlayBilling/
     BillingClient.gd          # the GDScript API (class BillingClient)
     export_plugin.gd          # adds the .aar + billing-ktx:8.3.0 to the Gradle build
     plugin.cfg
     bin/debug/GodotGooglePlayBilling-debug.aar
     bin/release/GodotGooglePlayBilling-release.aar
   ```
   ([installation guide](https://godot-sdk-integrations.github.io/godot-google-play-billing/installation.html)).
   Remove any older copy first.
3. **Project → Project Settings → Plugins:** enable **GodotGooglePlayBilling**. This adds it to
   `[editor_plugins]` in `project.godot`.
4. **Project → Export → Android:**
   - `gradle_build/use_gradle_build = true`
   - `gradle_build/export_format = 1` (AAB) for Play uploads. APK is fine for quick local tests.
   - `gradle_build/target_sdk = 36` if Godot 4.6's default is lower **(check the default)**.
   - `permissions/internet = true` (already on).
   - Release keystore set. The package name (`package/unique_name` in `export_presets.cfg`) must match Play Console.
5. Commit `addons/GodotGooglePlayBilling/` (it is small, about 46 KB) and the preset change.

**Billing works only with a build Play knows about.** At least one build with the plugin must be
uploaded to a test track, all products must be **Active**, and the phone's main Play account
must be a license tester. After that, debug builds run from the editor with the same package
name can buy too
([Play Console setup](https://godot-sdk-integrations.github.io/godot-google-play-billing/google_play_console_setup.html)).

### 1.2 Product types
In Play Console every one of ours is a **one-time product** (Play's new name for "in-app
products"; **Monetize with Play → Products → One-time products**,
[help](https://support.google.com/googleplay/android-developer/answer/1153481)).
Play has no "consumable" switch. The difference is only in **our code**: consume, or acknowledge.

| Product id (must equal `data/cosmetics.json`) | Price | Kind | In code |
|---|---|---|---|
| `supporter_pack` | 4.99 € | non-consumable | `acknowledge_purchase` |
| `studio_pro` | 2.99 € | non-consumable | `acknowledge_purchase` |
| `ink_colours` | 1.99 € | non-consumable | `acknowledge_purchase` |
| `outfit_wizard_hat` | 0.99 € | non-consumable | `acknowledge_purchase` |
| `outfit_chef_hat` | 0.99 € | non-consumable | `acknowledge_purchase` |
| `outfit_viking_helmet` | 0.99 € | non-consumable | `acknowledge_purchase` |
| `outfit_top_hat` | 0.99 € | non-consumable | `acknowledge_purchase` |
| `outfit_cat_ears` | 0.99 € | non-consumable | `acknowledge_purchase` |
| `outfit_flower_crown` | 0.99 € | non-consumable | `acknowledge_purchase` |
| `tip` | 1.99 € | **consumable** (can be bought again) | `consume_purchase` |

Product id rules: lowercase letters, digits, `_` and `.`; it must start with a letter or digit.
**An id can never be changed or reused once it is created**, so create them only after the list
above is final.

### 1.3 The plugin API (3.x) in one page
From the [quick start](https://godot-sdk-integrations.github.io/godot-google-play-billing/quickstart.html),
[methods](https://godot-sdk-integrations.github.io/godot-google-play-billing/api/methods.html) and
[signals](https://godot-sdk-integrations.github.io/godot-google-play-billing/api/signals.html) pages:

| Call | Result arrives as |
|---|---|
| `var bc := BillingClient.new()` then `bc.start_connection()` | `connected` / `connect_error(code, msg)` / `disconnected` |
| `bc.query_product_details(ids, BillingClient.ProductType.INAPP)` (**required before `purchase`**) | `query_product_details_response({response_code, debug_message, product_details})` |
| `bc.purchase(product_id)` → returns `{response_code, …}` (did the Play sheet open?) | `on_purchase_updated({response_code, debug_message, purchases})` |
| `bc.query_purchases(BillingClient.ProductType.INAPP)` | `query_purchases_response({response_code, purchases})`: **owned non-consumables + unconsumed consumables** |
| `bc.acknowledge_purchase(token)` | `acknowledge_purchase_response({response_code, token})` |
| `bc.consume_purchase(token)` (this also acknowledges) | `consume_purchase_response({response_code, token})` |

A purchase dictionary has `product_ids`, `purchase_token`, `purchase_state` (`PURCHASED` /
`PENDING`), `is_acknowledged`, `order_id`, `quantity`, and more. Response codes worth handling:
`OK`, `USER_CANCELED`, `ITEM_ALREADY_OWNED`, `SERVICE_DISCONNECTED`, `NETWORK_ERROR`,
`BILLING_UNAVAILABLE`.

### 1.4 Acknowledge, pending, restore: the three rules
1. **Acknowledge every non-consumable within 3 days, or Google refunds and revokes it.** For
   license-tester purchases the window is **3 minutes**
   ([testing guide](https://developer.android.com/google/play/billing/test)). The tip is
   consumed instead, which acknowledges it too.
2. **Never grant a `PENDING` purchase** (for example, cash payment at a shop). Show "Payment
   pending in Google Play". Grant it when a later `on_purchase_updated` or `query_purchases`
   reports `PURCHASED`.
3. **Restore = `query_purchases(INAPP)` at every startup** (and when the player taps "Restore
   purchases" in Settings). Play is the source of truth, so a reinstall or a new phone gets
   everything back with no account. This also catches purchases made while the game was closed
   and purchases that were never acknowledged (for example, the app was killed mid-purchase).

### 1.5 Adapter design for `scripts/autoload/store.gd`
Keep today's contract (`owns`, `buy`, `purchased`, `_complete`, `grant`, `earn_for_boss`, `equip`,
`test_mode`). Add a small **backend** layer so the rest of the game doesn't change.

```
Store (autoload, unchanged contract)
 ├── backend = "test"     debug builds with no plugin (editor, desktop, headless tests)
 ├── backend = "play"     Android with the GodotGooglePlayBilling singleton present
 └── backend = "none"     web and release desktop builds: buying is unavailable
```

**New contract entries** (additive, so other code keeps working):
- `available() -> bool`: purchases can be made on this platform ("play" or "test").
- `price_text(product_id) -> String`: the localized price from Play (e.g. "0,99 €").
  Fall back to `price_eur` from `cosmetics.json` only in test mode.
- `restore()`: re-queries owned purchases. Wire it to a "Restore purchases" button.
- Signals: `purchase_pending(product_id)` and `purchase_failed(product_id, reason: String)`.
  `reason` is `"cancelled"`, `"already_owned"`, `"unavailable"` or `"error"`.
- `test_mode()` returns `backend == "test"`. It stays `true` in the editor and in tests, as
  today, and becomes `false` on a real Android build or on web.

**Where each plugin call goes:**

| Store function | What it does with the plugin |
|---|---|
| `_ready()` | After loading `store.json` as today: if `OS.has_feature("android")` and `Engine.has_singleton("GodotGooglePlayBilling")` **(check the singleton name; the plugin's own name is `GodotGooglePlayBilling`)**, set `backend = "play"`, create `BillingClient`, connect all signals, call `start_connection()`. Otherwise use `"test"` if `OS.is_debug_build()` and not web, else `"none"`. |
| `_on_connected()` | `query_product_details(all product ids from data.products, INAPP)`, then `query_purchases(INAPP)`. **This is the startup restore.** |
| `_on_disconnected()` / `_on_connect_error()` | Retry `start_connection()` with backoff (2 s, 4 s, 8 s… up to 60 s). Owned items still work offline from `store.json`. |
| `_on_query_product_details_response(r)` | Cache the details per product id, for `price_text()` and as a guard for `buy()`. **(check the exact key that holds the formatted price in the details dictionary; print one on device.)** |
| `buy(product_id)` | `"test"`: `_complete(product_id)`, as today. `"none"`: `purchase_failed.emit(id, "unavailable")`. `"play"`: if the details aren't cached yet, query them and retry; else `var r := bc.purchase(product_id)`; if `r.response_code != OK`, emit `purchase_failed`. **Never call `_complete` here**: the result comes later. |
| `_on_purchase_updated(r)` | `OK` → `_process(p)` for each purchase. `USER_CANCELED` → `purchase_failed(id, "cancelled")`. `ITEM_ALREADY_OWNED` → `restore()`. Others → `purchase_failed(id, "error")`. |
| `_on_query_purchases_response(r)` | `OK` → `_process(p, silent = true)` for each purchase. Silent means no "thank you" popup; just make sure it's owned. |
| `_process(p, silent)` | If `PENDING`: `purchase_pending.emit(id)`, stop. If `PURCHASED`: for `tip`, `consume_purchase(token)` and remember token → id. For the others: grant at once (call `_complete`, or a silent variant that skips `purchased` when restoring), then `acknowledge_purchase(token)` if `not is_acknowledged`. |
| `_on_acknowledge_purchase_response(r)` | If not `OK`: leave it. The next startup `query_purchases` will see `is_acknowledged == false` and try again. |
| `_on_consume_purchase_response(r)` | `OK` → `_complete("tip")` (the thank-you). The tip grants nothing, so it is never stored in `owned`; `_complete` already skips it. |

Notes on the design:
- **Grant first, then acknowledge.** The money is already taken when `PURCHASED` arrives. If the
  acknowledgement fails, the next startup retries it. Never grant on `buy()` returning `OK`: that
  only means the Play sheet opened.
- **The Supporter Pack grants `studio_pro`.** A player who already owns Studio Pro can still buy
  the pack. The Bookshop should say "includes Doodle Studio Pro (you already own it)" so nobody
  feels tricked.
- **Refunds / revocation (later, optional).** Play stops returning a refunded item from
  `query_purchases`. Today `owned` mixes earned ids and bought ids, so we can't safely remove
  things. If we want revocation later: save `bought` (product ids) separately from `earned`, and
  rebuild `owned = earned + bought + their grants` after each successful `query_purchases`. For
  0.99 € cosmetics, not revoking is acceptable for v1.
- **Cloud save:** `store.json` is not part of the cloud save, and doesn't need to be. Play
  restores purchases on any phone signed in to the same Google account.
- **Prices shown in the game must come from Play** (`price_text`). Play converts prices into
  local currencies and includes VAT. The `price_eur` values in `cosmetics.json` are only the
  test-mode fallback.
- **Fraud:** without a server we trust the Play client. That is fine for cosmetics. If a backend
  (Firebase Cloud Function) arrives later, it can verify `purchase_token` with the Play Developer
  API.

### 1.6 Testing purchases with license testers
1. Play Console → **Settings → License testing** (some help pages now say **Manage account →
   Play apps settings → Monetization settings → License testing**) **(check)**. Add the Gmail
   addresses of the testers. The developer account is always a tester
   ([help](https://support.google.com/googleplay/android-developer/answer/6062777)).
2. Upload an `.aab` with the plugin to **Internal testing**, add the same people as testers,
   and have them install from the opt-in link.
3. Testers see **test cards**: "always approves", "always declines", and slow cards that end in
   approve or decline (useful to test `PENDING`). No real money changes hands
   ([testing guide](https://developer.android.com/google/play/billing/test)).
4. Test cases to run on a phone:
   - buy an outfit;
   - buy the Supporter Pack;
   - buy the tip twice in a row (it must be consumable);
   - cancel the Play sheet;
   - use the slow card (pending → approved);
   - uninstall and reinstall → everything comes back at startup;
   - airplane mode at startup → owned items still work.
5. Test purchases that are never acknowledged are refunded after 3 minutes. That is a quick way
   to check that the acknowledge call really runs.

---

## 2. AdMob rewarded ads in Godot 4.6

### 2.1 Install the Poing Studios plugin
1. Download `poing-godot-admob-v5.1.0.zip` (AssetLib "AdMob" by poing.studios, or
   [GitHub releases](https://github.com/poingstudios/godot-admob-plugin/releases)). Copy
   `addons/admob/` into the project.
2. **Project Settings → Plugins:** enable **AdMob**.
3. **Project → Tools → AdMob Manager → Android → Download & Install.** This fetches
   `android-template-v4.6.x.zip`, matching the exact Godot patch version, into
   `addons/admob/android/bin/`. Re-run it after every Godot update.
4. **Project Settings → `admob/general/android/app_id`:** set the real AdMob **App ID**
   (`ca-app-pub-XXXX~YYYY`). The default is Google's sample App ID
   `ca-app-pub-3940256099942544~3347511713`. The plugin writes it into the manifest as
   `com.google.android.gms.ads.APPLICATION_ID`.
5. The Gradle build must be on (same as for billing).
6. The Mobile Ads SDK adds the `AD_ID` permission, so in Play Console answer the **Advertising
   ID** declaration with "Yes, for advertising".

### 2.2 Test ids: use these until release
From Google's [test ads page](https://developers.google.com/admob/android/test-ads):

| What | Id |
|---|---|
| Sample App ID (Android) | `ca-app-pub-3940256099942544~3347511713` |
| **Rewarded** (demo unit) | `ca-app-pub-3940256099942544/5224354917` |
| Rewarded interstitial (not used: it's not opt-in enough for us) | `ca-app-pub-3940256099942544/5354046379` |

**Never tap real ads on your own phone.** Clicking live ads during testing can get the AdMob
account suspended. Use the demo unit ids in debug builds, and register your phone as a test
device (AdMob UI → Settings → Test devices, or `RequestConfiguration.test_device_ids`). The
device id appears in logcat as an `I/Ads` line.

### 2.3 Consent: Google UMP (we are in Portugal → GDPR applies)
- In the EEA, UK and Switzerland, Google requires a **Google-certified CMP using IAB TCF** to
  serve personalized ads. This has applied since 16 Jan 2024 (EEA/UK) and 31 Jul 2024 (CH).
  Without consent only non-personalized or **limited ads** serve, so fill and revenue are lower
  ([AdMob help](https://support.google.com/admob/answer/13554116)). **Google's UMP SDK is a
  certified CMP and is built into the Poing plugin.**
- Google says to call the consent update **at every app launch**, and not to request ads until
  `canRequestAds` is true. If a privacy options entry point is required, the app must show a
  visible button that reopens the form
  ([UMP guide](https://developers.google.com/admob/android/privacy)).
- Create the consent message in **AdMob → Privacy & messaging → European regulations (GDPR)**,
  with the languages we ship. Also add the US state regulations message if we distribute in the
  US.
- **Our timing (fits "no ads unless you want them"):** the game doesn't touch the ads SDK until
  the player first taps a "watch an ad" button. That first tap runs the consent flow (the form
  only appears where it's required), then the ad. From then on, `ads.json` remembers
  `ads_opted_in = true`, and the consent update runs at every launch as Google asks. A player
  who never taps an ad button never sees a consent form or loads the SDK. Google's docs assume
  ads are always shown, but they don't forbid lazy start-up **(check during AdMob review)**.
- **Privacy options button:** in Settings, show "Ad privacy choices" when
  `UserMessagingPlatform.consent_information.get_privacy_options_requirement_status() == REQUIRED`.
  It calls `UserMessagingPlatform.show_privacy_options_form()`.
- **Testing consent:** `ConsentDebugSettings.debug_geography = DebugGeography.Values.EEA`, plus
  your hashed device id in `test_device_hashed_ids`. `consent_information.reset()` simulates a
  first install (debug builds only).

Poing's real UMP API (from the plugin's own sample, `gdscript/sample/tabs/Ump.gd`; the bundled
"skill" docs show older names):

```gdscript
var req := ConsentRequestParameters.new()
UserMessagingPlatform.consent_information.update(req, _on_ok, _on_fail)
# _on_ok: if consent_information.get_is_consent_form_available():
#            UserMessagingPlatform.load_consent_form(func(form): if status == REQUIRED: form.show(_on_dismissed), _on_fail)
# consent_information.get_consent_status() -> UNKNOWN / NOT_REQUIRED / REQUIRED / OBTAINED
```

### 2.4 Children, Families policy and ad content
- **Target audience in Play Console:** choose **13+** age groups only (as the publishing guide
  already suggests). If any under-13 group is selected, the **Families policy** applies:
  - ads shown to children must come from a **Families self-certified ads SDK**;
  - no personalized ads for children;
  - a **neutral age screen** is required for mixed audiences;
  - every ad request to a child must be tagged child-directed
  ([Families policy](https://support.google.com/googleplay/android-developer/answer/9893335),
  [self-certified SDKs](https://support.google.com/googleplay/android-developer/answer/12918983),
  [AdMob guidance](https://support.google.com/admob/answer/6223431)).
- **Careful:** a cute doodle art style can make Play decide the app "appeals to children" even
  with a 13+ audience. Answer the appeal questions honestly. If Play pushes back, the fallback is
  a neutral age question before the first ad: under 13 → `tag_for_child_directed_treatment =
  TRUE`, no personalization (or simply no ads for them).
- **Always** set `RequestConfiguration.max_ad_content_rating = MAX_AD_CONTENT_RATING_G` (or `PG`).
  The game is family-friendly, and a rating-G cap keeps ads in line with the content rating.
- No mediation networks. AdMob alone keeps the Data safety form and Families compliance simple.

### 2.5 Rewarded ad flow (Poing API)
From the plugin's rewarded sample and Google's
[rewarded guide](https://developers.google.com/admob/android/rewarded):

1. `RewardedAdLoader.new().load(unit_id, AdRequest.new(), load_cb)`, where
   `load_cb.on_ad_loaded(ad)` and `load_cb.on_ad_failed_to_load(err)` are the callbacks.
2. `ad.full_screen_content_callback = cb`, with `on_ad_dismissed_full_screen_content` and
   `on_ad_failed_to_show_full_screen_content`.
3. `ad.show(reward_listener)`. `reward_listener.on_user_earned_reward(item)` is **the only place
   to grant a reward**. For Google ads it fires before "dismissed".
4. Call `ad.destroy()` and drop the reference on dismiss or show-failure; an ad is shown only once.
5. Loaded ads **expire after 1 hour**, so reload a cached ad that is older than about 55 minutes.

### 2.6 Adapter design for `scripts/autoload/ads.gd`
Keep the contract (`left_today`, `can_show`, `show_rewarded(reward_id, on_done)`, `test_mode`,
`watched`). The daily cap logic stays as it is and stays **ours**: AdMob has frequency capping
too, but our own cap works offline and in test mode.

```
Ads (autoload)
 ├── backend = "test"    debug / editor / headless: instant reward (as today), or a placeholder card
 ├── backend = "admob"   Android with the "PoingGodotAdMob" singleton present
 └── backend = "none"    web and release desktop builds: ad buttons hidden
```

**New contract entries:**
- `available() -> bool`: "admob" or "test". UI hides ad buttons when this is false.
- `privacy_options_required() -> bool` and `show_privacy_options()`, for the Settings button.
- `test_mode()` returns `backend == "test"`.

**Flow inside `show_rewarded(reward_id, on_done)`:**
1. `if not can_show(reward_id): on_done.call(false); return` (unchanged).
2. `"test"`: as today, `_count(reward_id)` then `on_done.call(true)`.
3. `"none"`: `on_done.call(false)`.
4. `"admob"`:
   1. If the SDK isn't started yet: `await _ensure_started()`. This runs the UMP update, shows
      the form if it's required, then sets `RequestConfiguration` (`max_ad_content_rating = G`,
      test device ids in debug builds) and calls `MobileAds.initialize(...)`. It sets
      `ads_opted_in = true` in `ads.json`.
   2. If consent ended in a state where ads can't be requested (an error, or the form was
      dismissed in a way that blocks ads) → `on_done.call(false)` with a friendly
      "Ads aren't available right now".
   3. If no cached ad is ready: load one, with a **~8 s timeout** and a spinner on the button. On
      failure or timeout → `on_done.call(false)` and "No ad available, try again later". **This
      doesn't use up a daily slot.**
   4. Show it, with `earned := false`. `on_user_earned_reward` sets `earned = true`.
   5. On dismissed: if `earned`, call `_count(reward_id)` and `on_done.call(true)`; otherwise call
      `on_done.call(false)`. Destroy the ad. If `left_today() > 0`, preload the next one.
   6. On show failure: `on_done.call(false)`, destroy, and don't count it.
5. Mute game audio while the ad plays, and unmute in the dismiss / failure callbacks.

**`_ready()`:** load `ads.json` as today. On Android with the plugin, if `ads_opted_in` is true,
run the consent update in the background (Google's "every launch" rule) and preload one ad.
Never show anything on launch.

**Ad unit id:** the **demo id** when `OS.is_debug_build()`, the real one in release. Ad unit ids
aren't secret, so the real one can live in `data/cosmetics.json` under `"ads"`, for example
`"admob_rewarded_android": "ca-app-pub-…/…"`. The App ID goes in Project Settings (2.1).

**One ad unit or several?** One rewarded unit is enough. Our `reward_id` (`offline_double`,
`daily_chest`) is passed to our own callback, not to AdMob. Separate units per placement only
help with reporting; that's optional.

---

## 3. Web build

- No Google Play Billing and no AdMob on the web: neither plugin supports it, and the
  AdSense/AdMob web formats don't fit rewarded play. Web portals like CrazyGames or Poki have
  their own rewarded SDKs. That's a separate project, only if we ever publish there
  (`docs/big_vision.md` §9).
- `Store.backend = "none"` and `Ads.backend = "none"` when `OS.has_feature("web")`.
  `test_mode()` is **false** on web. Free test purchases must never happen in a public build.
- Bookshop on web: show the items and their looks, with a **"Available in the Android app"**
  label (and later a Play Store link) instead of a price button. Earned cosmetics (boss outfits)
  still unlock and can be worn, because `grant()` and `earn_for_boss()` need no backend.
- Ad buttons on web: hide them (`Ads.available() == false`). The reward stays out of reach on
  web, so the welcome-back screen just shows the normal amount.
- Desktop release builds behave like web (`"none"`). Desktop debug builds and the editor keep
  `"test"`, so we can still develop the Bookshop.

---

## 4. Owner's checklist (things only the account owner can do)

Do these in order. Items 1–4 are needed before any real purchase can be tested.

### Google Play Console
1. **Developer account** ($25 once; personal accounts need ID verification and the closed test
   with 12 testers for 14 days, see `docs/publishing_guide.md`).
2. **Payments profile / merchant account:** Play Console → **Setup → Payments profile**
   (or **Monetization setup**) **(check menu name)**. This creates the Google payments merchant
   profile that receives payouts. Add a bank account (IBAN) and verify it with the small test
   deposit. Billing only works from a supported merchant location; Portugal is one
   ([help](https://support.google.com/googleplay/android-developer/answer/1153481)).
3. **Tax info** in the payments profile. **VAT is handled by Google:** for EU customers, Google
   determines, charges and remits VAT on Play purchases, and EEA prices are tax-inclusive.
   A developer based in an EU country other than Ireland is not charged local VAT on the supply
   to Google ([tax help](https://support.google.com/googleplay/android-developer/answer/138000)).
   Your own **income** from payouts still has to be declared in Portugal (e.g. as self-employed
   income): ask an accountant once, before the first payout.
4. **Create the 10 one-time products** (Monetize with Play → Products → One-time products), with
   ids **exactly** as in `data/cosmetics.json` (table in 1.2). For each:
   - title and description (short, honest: "Looks only");
   - default price in EUR, then let Play auto-fill other countries;
   - **Tax and compliance → EEA classification: "Digital Content"** for all ten (see EU note
     below);
   - **Activate**.
5. **License testers** (1.6), and an internal testing track with a billing build uploaded.
6. **App content** (Policy → App content):
   - **Ads:** "Yes, my app contains ads" (the store page then shows "Contains ads").
   - **Advertising ID:** yes, used for advertising (AdMob).
   - **Target audience:** 13+ only (2.4).
   - **Content rating** (IARC questionnaire): answer "yes" to in-app purchases and to digital
     purchases; there is no gambling and no loot boxes. Cartoon violence, no blood.
   - **Data safety:** see below.
   - **Privacy policy URL:** see below.
7. **EU Digital Services Act trader status.** Selling in-app products makes us a **trader**.
   Existing accounts must declare by **1 Feb 2027**; new accounts declare when they're created.
   From **1 Mar 2027**, a trader's **address and phone number are shown publicly** on the store
   page. For a personal account this means your own address, unless you use a business address
   you can document. Set it in **Manage account → Account details → About you**
   ([help](https://support.google.com/googleplay/android-developer/answer/17594752),
   [news](https://9to5google.com/2026/11/27/android-app-developers-will-have-to-publicly-post-address-phone-number-in-2027/)).
   Misdeclaring can get the account suspended. **Decide this early.**

### AdMob
8. **AdMob account** (admob.google.com) with the same Google account. Add the payments info and
   tax info there too (AdMob pays separately from Play).
9. **Add the app** (Android). Link it to the Play listing once it's published (it can start
   unlinked). Copy the **App ID** → Project Settings `admob/general/android/app_id`.
10. **Create one ad unit of type Rewarded** (reward amount 1, reward item "bonus"; our code
    decides the real reward). Copy the **ad unit id** for `cosmetics.json`.
11. **app-ads.txt:** put the line AdMob gives you in `app-ads.txt` at the root of the **developer
    website** listed on the Play store page (GitHub Pages works). Then press **Verify app** in
    AdMob. Ads won't fully serve until the app is verified and passes the "app readiness"
    review ([help](https://support.google.com/admob/answer/9363762)).
12. **Privacy & messaging:** create and publish the GDPR consent message (and the US states one
    if distributing there). Tell me which languages to cover.
13. **Blocking controls (recommended):** block sensitive categories (gambling, dating, etc.) and
    set the max ad content rating to G or PG at account level too.

### Privacy policy (one public page, e.g. GitHub Pages)
Must say, in plain words:
- the save is stored on the device, and, if the player links an account, in Firestore;
- **purchases are processed by Google Play**; we never see card details;
- **ads are served by Google AdMob** only when the player chooses to watch one. AdMob may collect
  device identifiers (advertising ID), IP-based approximate location, ad interactions and
  diagnostics, for advertising, analytics and fraud prevention. Link to Google's "How Google uses
  information from sites or apps that use our services";
- how to change ad consent (the in-game "Ad privacy choices" button) and how to reach you.

### Data safety form (Google Play)
For the AdMob part, Google's own disclosure lists data that is **collected and shared** and
**encrypted in transit**
([AdMob data disclosure](https://developers.google.com/admob/android/privacy/play-data-disclosure)):
- **Location → Approximate location** (from IP);
- **App activity → App interactions** (ad views, taps);
- **App info and performance → Diagnostics**;
- **Device or other IDs** (advertising ID, app set ID).

Purpose: advertising/marketing, analytics, fraud prevention. Add what cloud save / Hall of Fame
already collect (a nickname and score, an account id). Google Play Billing itself is handled by
Google **(check whether the form wants "Purchase history"; it does if we ever store purchases
on our own server)**.

### EU consumer law for digital goods (Portugal is in the EU)
- EU consumers normally have a **14-day right of withdrawal**. For **digital content delivered
  immediately**, that right can be excluded. In Play Console, classify each product as
  **Digital Content** under Tax and compliance; Play then excludes withdrawal and handles the
  consumer's acknowledgement at checkout. "Service" would make every product refundable for 14
  days ([classification help](https://support.google.com/googleplay/android-developer/answer/10463498),
  [EEA refund policy](https://support.google.com/googleplay/answer/15576634)).
- Refunds are still owed if an item is defective, missing or not as described. That's another
  reason to **restore purchases at startup** and to describe every item honestly ("looks only").
- Show the **final price including VAT** (the Play price string does this) and say clearly what
  each product contains, like the `desc` fields in `cosmetics.json`.
- No loot boxes, no premium currency, no "limited time!" pressure: this also keeps us clear of
  the EU's tightening rules on in-game currencies and dark patterns.

### Fees (for planning)
Since **30 Jun 2026** in the EEA, UK and US, Google's **service fee is 10% on the first $1M** of
yearly earnings, plus a **5% billing fee** for Play Billing transactions, so about **15% in
total** for us ([Android Developers Blog](https://android-developers.googleblog.com/2026/06/play-expanded-billing.html)).
A 0.99 € outfit (VAT-inclusive) pays out roughly 0.69 € after Portuguese VAT (23%) and fees
**(estimate)**.

---

## 5. What Claude can do once the accounts exist

Send me: the AdMob **App ID**, the rewarded **ad unit id**, confirmation that the 10 products are
**Active**, and that an internal-testing build exists. **Never send passwords or the keystore.**
Then I can:

1. **Install both plugins**: add `addons/GodotGooglePlayBilling/` (3.2.0) and `addons/admob/`
   (v5.1.0, with the Godot 4.6 Android template), enable them in `project.godot`, and switch the
   Android preset to the Gradle build, AAB and target SDK 36.
2. **Write the `store.gd` "play" backend** (1.5): connection with retry, product details and
   localized prices, purchase / acknowledge / consume, pending handling, startup restore and the
   "Restore purchases" button. Keep the contract, and add `available()`, `price_text()`,
   `restore()`, `purchase_pending` and `purchase_failed`.
3. **Write the `ads.gd` "admob" backend** (2.6): lazy UMP consent on the first tap, a G rating
   cap, preload / expiry, reward only on `on_user_earned_reward`, the "Ad privacy choices"
   Settings button, and demo ids in debug builds.
4. **Web and desktop "none" backends**: "Available in the Android app" in the Bookshop, ad
   buttons hidden, and `test_mode()` false outside debug builds.
5. **Tests**: headless tests that the backend choice and the contract still hold (test mode in
   headless, purchase-result handling fed with fake purchase dictionaries, the tip never stored
   in `owned`, pending never granted).
6. **Drafts**: the privacy policy page text, the `app-ads.txt` file, Data safety answers, the
   in-app product titles/descriptions, and an updated `docs/publishing_guide.md` (API 36,
   "Contains ads", DSA trader status).

What I **can't** do: create or verify accounts, enter bank, tax or ID details, accept
agreements, press "Activate" on products, upload builds to Play Console, or test real purchases
on a phone. Those stay with the owner. After each internal-test build, a short device test
(1.6, step 4) from the owner is what closes the loop.
