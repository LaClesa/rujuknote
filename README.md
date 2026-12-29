# rujuknote

![RujukNote](docs/screenshot.png)

A referral handover note that a village midwife writes on a phone and sends to the receiving hospital.

## Problem

When a patient is transferred from a village midwife to a hospital, the receiving staff often have no record of what was already attempted. Tests get repeated, time is lost, and each facility trusts the other less.

## Approach

The app produces a plain-text handover that can be read in any chat app, with nothing to install at the hospital.

1. Start an urgent referral with one tap, or reopen an unfinished draft.
2. Record minimum identifiers, age, obstetric context, the reason for referral and the destination.
3. Record observations and interventions with their time, dose and route.
4. Check what is missing, read the exact text, then share it.

Rules the handover follows:

- **Missing is not "none".** An empty field or unknown number means it was not recorded. It is never read as zero or as "no allergies".
- **Times are not guessed.** If the time of an intervention is unknown, the note says so instead of using the time it was typed in.
- **Late entries are visible.** An entry typed in well after it happened (the threshold is 30 minutes) is marked as such.
- **Corrections keep history.** A corrected or withdrawn entry is marked in storage rather than deleted.
- **Nothing blocks an urgent referral.** Validation issues are advice only.
- **Shared does not mean delivered.** The app only knows that the text was handed to another app. Confirm by phone that the hospital has it.

Times are stored as local wall-clock time without a time zone. Both facilities are assumed to be in the same zone.

This is a communication aid. It is not a medical record system, it gives no clinical advice, and it does not replace calling the hospital or any required referral form.

## Setup

You need Flutter 3.24 or later (CI uses 3.29.3), the Android SDK and JDK 17.

```sh
flutter create --platforms=android .
rm -f test/widget_test.dart
cp .env.example .env
```

`flutter create` generates the Android build files around the committed `AndroidManifest.xml`. It also adds a template widget test that does not match this app, which is why it is removed.

Edit `.env`:

| Key | Meaning |
| --- | --- |
| `FACILITY_NAME` | Referring facility shown in the handover |
| `MIDWIFE_NAME` | Referring clinician shown in the handover |
| `DEFAULT_COUNTRY_CODE` | Digits only, without `+`. Replaces the leading 0 of a local number |
| `RECEIVING_WHATSAPP_NUMBER` | The hospital's WhatsApp number. Check it carefully, since patient data goes to it |

Then run on a connected device or emulator:

```sh
flutter run --dart-define-from-file=.env
```

The values are compiled into the app. Changing them requires a rebuild, and they must not contain secrets. To build an installable package, pass the same flag to `flutter build apk`.

The design uses Atkinson Hyperlegible and IBM Plex Mono. The font files are not bundled, so the platform font is used unless the device provides them. See the note in `pubspec.yaml` to bundle them.

## Checks

**The npm gate does not compile or test any Dart.** It covers only the TypeScript reference rules in `spec/`. A passing `npm test` says nothing about whether the app builds or behaves correctly, so the Flutter checks must pass separately.

TypeScript reference rules (Node 22):

```sh
npm install
npm run typecheck
npm test
npm run build
```

Flutter app:

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --debug --dart-define-from-file=.env
```

The handover and phone rules exist twice: the reference in `spec/handover.ts` and the shipping code in `lib/logic/`. Both test suites run the cases in `fixtures/handover_cases.json` to detect drift. Drift in behaviour that no case covers goes unnoticed, so when a rule changes, add a case and update both implementations.

## Privacy limits

The app holds identifiable health information. Know these limits before using it with real patients, and check them against local law and facility policy.

- Records are stored on the phone in shared preferences. The app adds **no encryption and no app lock**. Use a screen lock and device encryption, and avoid shared or rooted phones.
- Android cloud backup is disabled. Some manufacturers' device-to-device transfer tools may still copy app data.
- There is no sync or server copy. A lost or broken phone, clearing app storage or uninstalling the app loses the records.
- Once shared, the text is outside the app's control. It stays in chat histories, chat backups and notifications on both sides, and can be forwarded.
- If WhatsApp is not installed, a `wa.me` link may open in a browser, which can keep the whole handover text in its history.
- Text copied to the clipboard may be visible to other apps, the keyboard's clipboard history or a synced device. Clear it after pasting.
- Record only what the receiving staff need.

## License

MIT. See `LICENSE`.
