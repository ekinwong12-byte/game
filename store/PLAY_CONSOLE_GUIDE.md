# Publishing Bistro Tycoon on Google Play

Everything here is ready except the steps that need your own Google Play developer account.

## Files

| File | What it is |
|---|---|
| `export/android/BistroTycoon.aab` (sent separately, not in git) | The signed app bundle to upload |
| `export/android/BistroTycoon_test.apk` (sent separately) | The same game as an APK to install on your own phone/tablet first |
| `android_signing/bistro_upload.keystore` + `README_KEY.txt` (sent separately, **never commit**) | Your upload key and its password |
| `store/listing_*.txt` | Store listing text: English, 简体中文, 繁體中文 |
| `store/release_notes.txt` | "What's new" for version 1.0.0 |
| `store/privacy_policy.html` | Privacy policy page to put online (needs a public URL) |
| `store/graphics/` | Icon 512, feature graphic 1024x500, phone and tablet screenshots |

## App facts (for the forms)

- Package name: `com.bistrotycoon.game` (permanent: cannot be changed after the first upload)
- Version: 1.0.0 (version code 1). Raise `version/code` in the Android export preset for every update.
- Category: Game > Simulation. Free. No ads. No in-app purchases.
- Works offline; the app asks for **no permissions** and has no internet access.
- Languages: English, Chinese (Simplified), Chinese (Traditional).

## Step by step

1. **Developer account**: <https://play.google.com/console> (one-time US$25, identity verification).
2. **Create app**: name "Bistro Tycoon", default language English (United States), Game, Free.
3. **Internal testing** (Testing > Internal testing): create a release, upload `BistroTycoon.aab`.
   When asked about **Play App Signing**, accept it (Google keeps the app signing key; your keystore is the *upload* key).
   Paste the release notes, roll out to yourself, install from the Play link and play a bit.
4. **Store listing** (Grow > Store presence > Main store listing): paste `listing_en-US.txt`, then
   *Manage translations* > add Chinese (Simplified) and Chinese (Traditional) from the other two files.
   Upload the icon, feature graphic and screenshots from `store/graphics/`.
5. **Privacy policy**: put `privacy_policy.html` online (for example GitHub Pages, or your own website next
   to the web version of the game) and paste its URL in App content > Privacy policy.
6. **App content** questionnaires:
   - Ads: *No ads*.
   - Data safety: *Does your app collect or share user data?* **No**.
   - Content rating (IARC): a restaurant management game, no violence, no gambling, no user
     communication, no purchases → expect **Everyone / PEGI 3**.
   - Target audience: choose your age groups (if you include under-13s, the Families policy applies;
     the game has no ads or data collection, so it fits).
   - Government app: no. Financial features: none. News app: no.
7. **Closed testing (new personal accounts)**: Google requires a closed test with **at least 12 testers
   for 14 days in a row** before you can apply for production. Create a closed-testing track, add the
   testers' Google account emails, and share the opt-in link.
8. **Production**: after the closed test, apply for production access, create a production release with
   the same `.aab`, and send it for review (usually a few days).

## Updating the game later

1. In Godot: Project > Export > Android: raise **Version code** (2, 3, ...) and **Version name** (1.0.1, ...).
2. Export with your keystore (Export > Android > Keystore > Release: the `.keystore` file, user
   `bistro_upload`, the password from `README_KEY.txt`). Before exporting the first time on your computer, use
   Project > Install Android Build Template, and set the Android SDK path in Editor Settings.
3. Upload the new `.aab` as a new release.
