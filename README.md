# PhoneCheck

Small personal iPhone diagnostics app (iOS 17 or later).

## Features

- Status: thermal state, battery, brightness, CPU, RAM, storage, network, device details
- Widget: thermal state (Home Screen and Lock Screen)
- Tests: dead pixels, touch grid, multitouch
- Diagnostics: sensors, compass, traffic statistics, speed test, performance
  test and chart, floating bubble, RGB pickup lamp, LED marquee, blue-green
  screen check, speaker clean, regex test, ruler, pasteboard, system fonts

## Still to add

- Audio, camera, flashlight, vibration and sensor pass/fail tests, "Run all"
- Info tab (including TDP, labeled as an estimate)
- Stress test
- Shareable test report

## Build

1. Push to `main`, or run "Build IPA" from the Actions tab.
2. Download the PhoneCheck artifact and unzip it to get `PhoneCheck.ipa`.
3. Sideload it with SideStore or AltStore. Keep the app extension if asked,
   otherwise the widget will be missing.

With a free Apple ID the app must be re-signed every 7 days.

## Limits

- iOS exposes a thermal state, not a temperature.
- The widget refreshes when iOS allows it, so it can be out of date.
- The floating bubble only appears inside the app.
