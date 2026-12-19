# Mazaya app

The app for employees, their families and merchants: [backend](../mazaya), [admin portal](../mazaya_admin).

## Screenshots

<table>
<tr>
<td align="center"><img src="docs/screenshots/01-home.png" width="230" alt="Home screen with trending offers"><br>Home and trending offers</td>
<td align="center"><img src="docs/screenshots/02-offer-details.png" width="230" alt="Offer details with terms and branches"><br>Offer details</td>
<td align="center"><img src="docs/screenshots/03-digital-card.png" width="230" alt="Digital card with a changing QR code"><br>Digital card</td>
</tr>
<tr>
<td align="center"><img src="docs/screenshots/04-merchant-scan.png" width="230" alt="Merchant scan showing an eligible family member"><br>Merchant: check a card</td>
<td align="center"><img src="docs/screenshots/05-merchant-stats.png" width="230" alt="Merchant statistics with daily uses"><br>Merchant: statistics</td>
</tr>
</table>

## Web preview

    ./build.sh && docker compose up -d      # http://localhost:7002

## Android: debug

    adb reverse tcp:8085 tcp:8085           # lets the phone reach the backend on this machine
    flutter run -d <device> --dart-define-from-file=config/dev.json

## Android: release

    cp config/prod.example.json config/prod.json   # set the real server address (once)
    scripts/build_release.sh prod                  # bumps the version, then builds the APK

Use the script, not a plain `flutter build`, so the version is bumped. `config/*.json` is not committed,
except the examples. The APK is `build/app/outputs/flutter-apk/app-release.apk`, also written as
`build/app/outputs/apk/release/mazaya-release.apk` (`mazaya-release-DEBUGKEY.apk` until a key is set up).

Signing: copy `android/key.properties.example` to `android/key.properties`. Create the key once and keep a
backup, because updates must be signed with the same key:

    keytool -genkeypair -v -keystore android/keystore/mazaya-release.jks -alias mazaya -keyalg RSA -keysize 2048 -validity 10000

Without it the release is signed with the debug key and cannot be updated over a properly signed one.

## Changing the server on an installed app

Tap 15 times quickly on the **مزايا** header of the sign-in screen, on your name in Account, or on the
error text when the home screen cannot load. Turn on **Custom connection**, enter the address and apply.
The server is checked first; a real change signs you out. Switching it off returns to the build's server.

Use HTTPS outside a test network. iOS is not part of V1.
