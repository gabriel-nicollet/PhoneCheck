# PhoneCheck

Small personal iPhone diagnostics app (iOS 17 or later).

## In this version

- Status: thermal state, CPU, RAM, battery, storage
- Widget: thermal state (Home Screen and Lock Screen)
- Tests: dead pixels, touch grid, multitouch

## Still to add

- Audio, camera, flashlight, vibration and sensor tests
- Info tab (including TDP, labeled as an estimate)
- Stress test
- Shareable test report

## Build

1. Push this folder to a GitHub repository.
2. Open the Actions tab and wait for "Build IPA".
3. Download the PhoneCheck artifact and unzip it to get `PhoneCheck.ipa`.
4. Sideload it with SideStore or AltStore. Keep the app extension if asked,
   otherwise the widget will be missing.

With a free Apple ID the app must be re-signed every 7 days.

## Limits

- iOS exposes a thermal state, not a temperature.
- The widget refreshes when iOS allows it, so it can be out of date.
