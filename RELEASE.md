# Releasing Shelved to TestFlight

Everything in the repository is ready for an upload. What's left needs your
Apple Developer account, so it can't be scripted from here.

## Already done in the project
- App icon (`Shelved/Assets.xcassets/AppIcon.appiconset/AppIcon.png`, drawn by `Scripts/make-app-icon.swift`).
- Privacy manifest (`Shelved/PrivacyInfo.xcprivacy`): no tracking, no collected data, UserDefaults reason `CA92.1`.
- `ITSAppUsesNonExemptEncryption = NO` in `Config/Info.plist` (HTTPS only), so uploads skip the export-compliance question.
- App Group entitlement on the app and the widget (`group.com.rohansubramaniam.Shelved`).
- Version `0.1`, build `1` (`MARKETING_VERSION` / `CURRENT_PROJECT_VERSION`, the same in the app and the widget).

## One-time setup
1. **Join the Apple Developer Program** (paid) if you haven't.
2. **Pick your team** in Xcode: select the Shelved project → each of the *Shelved* and *ShelvedWidget* targets → Signing & Capabilities → Team. Automatic signing creates the App IDs and the App Group.
   - If `com.rohansubramaniam.Shelved` is taken, change the bundle IDs (app, `.Widget`, and the App Group in both `.entitlements` files plus `WidgetSnapshotStore.appGroupID`) to something you own.
3. **Create the app in App Store Connect**: My Apps → + → New App, with the same bundle ID. The name "Shelved" may be taken; the store name can differ from the bundle name.
4. **TMDB token for the build**: make sure `Config/Secrets.xcconfig` exists on the machine that archives, or films and shows won't work in the TestFlight build.

## Each release
1. Bump `CURRENT_PROJECT_VERSION` (every upload needs a new build number) and, for a new version, `MARKETING_VERSION`. Do it for both targets.
2. Run the tests: `xcodebuild test -scheme Shelved -destination 'platform=iOS Simulator,name=iPhone 18 Pro'`.
3. Product → Archive (destination "Any iOS Device").
4. In the Organizer: Distribute App → App Store Connect → Upload.
5. In App Store Connect → TestFlight: wait for processing, answer any questions, add testers. Internal testers can install right away; external testers need a short Beta App Review.

## Before an App Store (not just TestFlight) release
- Screenshots, description, keywords, support URL, privacy policy URL.
- App Privacy answers: "Data Not Collected" matches the privacy manifest.
- TMDB attribution is in Settings → About, as TMDB's terms require.
