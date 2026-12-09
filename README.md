# Placement V2

Placement V2 is an unofficial, substantially modified Android app based on [IMG's original Placement Flutter app](https://github.com/IMGIITRoorkee/placement-flutter). The original app and its design are credited to the Information Management Group (IMG), IIT Roorkee.

This fork keeps the Channel i placement workflow and adds focused result search, student profile links, custom result alerts, backend status, and supported-version checks.

Placement V2 can be installed alongside IMG's original Placement and Internship app from the Play Store. They are separate apps and keep their data independently.

## What the app includes

### Placement and application features

- Browse placement and internship profiles, review role details and eligibility, and apply through Channel i.
- Review your application status and available calendar information in the app.
- Browse placement results by company or branch, and choose the academic year and Placement or Internship results.

### Result search and student profiles

- Search the company-wise or branch-wise overview by company/branch, student name, or enrollment number.
- Within an individual result, search by student name, enrollment number, or accepted-offer status (`yes` or `no`).
- Sort results alphabetically A–Z or Z–A, or by date added.
- Result overview pages show offer totals and the number of matching entries where available.
- Use the profile-link control on an individual result page to make eligible student names open their Channel i profiles in a browser. A usable enrollment number must be present, and the browser may ask you to sign in to Channel i.
- Use the CGPA control to show each student's latest CGPA and semester, with a separate history button for available semester-wise CGPA and SGPA records. Academic records are cached on the device for seven days.

### Appearance

- Choose **System**, **Light**, or **Dark** in **Profile > Theme**. System follows the phone's theme. Theme changes are animated, with app bars, system bars, links, and the native launch background adjusted for the selected appearance.

### Notifications

Open **Profile > Notification settings** to choose which result alerts to receive:

- **Placement results** and **Internship results** have separate switches and are enabled by default. Turn both off to disable result alerts.
- Android notification permission is required.
- The page checks the custom checker's heartbeat every 30 seconds while open and reports whether it is online and whether the results feed is ready. You can also refresh the status manually.

Automatic result alerts depend on the separate [Channel i checker](https://github.com/HUKA-Taro/channeli-checker) reaching the Channel i results feeds and sending through Firebase Cloud Messaging (FCM). The checker can continue polling a feed even when no users subscribe, unless checking is manually disabled. If the checker or a feed is unavailable, Placement V2 can still browse profiles and results, but alerts may be delayed. Android may deliver notifications after the app is swiped away from Recents; force-stopping the app can prevent delivery until it is reopened.

New result alerts and backend status notifications rely on a custom backend, which can also notify you when it goes offline or comes back online. Firebase Analytics collects its standard app activity data.

### App updates

- On startup, the app checks a minimum supported build policy stored in Firestore. If the installed build is below the required minimum, the app asks you to install the required release before continuing. A cached policy can be used if Firestore cannot be reached.
- **Profile** shows the installed version and lets you check again. When an update is required, the app opens the release APK download and Android asks you to confirm installation. Android does not allow the app to install an APK silently.

The Firestore version policy and release APK link must be kept current for this update flow to work.

## Install on Android

1. Open the [Placement V2 Releases](https://github.com/HUKA-Taro/placement_v2/releases) page and download the APK asset from the latest release.
2. Open the downloaded APK. If Android asks, allow your browser or file manager to install unknown apps, then return to the APK and install it.
3. Sign in with your Channel i account and allow notifications if you want alerts.

You do not need to uninstall IMG's Play Store app. Placement V2 is a separate Android app, so both apps can remain installed with separate data and settings.

To update Placement V2, install a newer V2 APK over the existing V2 app. Android requires the same package ID and signing key for an in-place update. If Android reports a signature mismatch, uninstall the old **Placement V2** first, then install the new APK. This clears that V2 app's local data but does not require removing IMG's Play Store app.

## Build locally

Install Flutter and the Android SDK, configure the Android app with the correct Firebase project, and configure the local release signing key. Then run:

```sh
flutter pub get
flutter build apk --release
```

The signed APK is written to `build/app/outputs/flutter-apk/app-release.apk`. Set the app version in `pubspec.yaml` before building. Keep the release tag, APK filename, and app version consistent. Do not commit the local signing key or `android/key.properties`; retain the signing key to publish in-place updates.

## Credits

- Original app and design: [Information Management Group (IMG), IIT Roorkee](https://github.com/IMGIITRoorkee/placement-flutter).
- Placement V2 modifications: HUKA_Taro.
