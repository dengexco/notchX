# Releasing notchX

A release needs three things that only the maintainer can create: an Apple Developer ID
certificate, Apple notarization, and the Sparkle update key. Until they exist, builds from
source run fine but downloaded builds show an "unidentified developer" warning and can't
auto-update.

## 1. One-time setup

### Apple Developer ID
1. Join the [Apple Developer Program](https://developer.apple.com/programs/).
2. In Xcode › Settings › Accounts, add your Apple ID and create a **Developer ID Application**
   certificate.
3. In the project's **Signing & Capabilities**, pick your team for the `notchX` and
   `BoringNotchXPCHelper` targets.
4. Create an app-specific password at appleid.apple.com and store it for notarization:

   ```bash
   xcrun notarytool store-credentials notchx-notary --apple-id YOU@EXAMPLE.COM --team-id TEAMID
   ```

### Sparkle update key
Sparkle only installs updates signed with your private EdDSA key.

1. Build once in Xcode so Sparkle is downloaded, then run its key tool (it's in DerivedData under
   `SourcePackages/artifacts/sparkle/Sparkle/bin`):

   ```bash
   ./generate_keys
   ```

   The private key is saved in your login Keychain. **Back it up** (`./generate_keys -x key.txt`)
   and never commit it. If you lose it, existing users can't receive updates.
2. Add the printed public key to `notchX/Info.plist`:

   ```xml
   <key>SUPublicEDKey</key>
   <string>…your public key…</string>
   ```

### Update feed
The app checks `https://dengexco.github.io/notchX/appcast.xml`. Enable **GitHub Pages** for the
repository and publish the `updater/` folder (or point `SUFeedURL` in `Info.plist` elsewhere).

## 2. Each release

1. Bump `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` for the `notchX` target.
2. Make sure CI is green and test the app (including the launch animation, launcher and notch).
3. **Product › Archive**, then **Distribute App › Direct Distribution** (signs with Developer ID
   and notarizes).
4. Build the DMG:

   ```bash
   Configuration/dmg/create_dmg.sh "path/to/notchX.app"
   ```

5. Sign the DMG for Sparkle and add it to the appcast:

   ```bash
   ./sign_update notchX.dmg      # prints sparkle:edSignature and length
   ./generate_appcast path/to/folder-with-dmgs   # or edit updater/appcast.xml by hand
   ```

6. Create a GitHub release with the DMG attached, then publish the updated `updater/appcast.xml`.

## Automating it later

Once the certificate and key exist, these steps can run in GitHub Actions with the
certificate, notary password and Sparkle private key stored as encrypted repository secrets.
