# Remind Me

A Flutter task manager that syncs with Google Tasks.

Android uses a periodic WorkManager job to sync approximately every 24 hours when connected. Daily reminders use a separate inexact repeating alarm at the selected local time. Android may delay delivery. Task updates refresh the saved reminder data without replacing the alarm.

Closing the app or removing it from Recents leaves both schedules in place. After reboot and unlock, Android restores the work and the app restores its reminder from cached tasks. Before the reminder time, the first check is scheduled for today. At or after that time, recovery checks immediately and schedules tomorrow. Recovery can alert again after a dismissal. Ordinary opens, resumes and late alarm deliveries avoid repeating an alert already posted that day.

Android suspends both schedules after **Force stop** until the app is reopened. Clearing storage removes the account, settings and tasks. Launch the app to restore periodic sync and set up an account and task list again to restore reminders.

Run commands in PowerShell from the repository root unless stated otherwise.

## Prerequisites

- [Flutter](https://docs.flutter.dev/get-started/install) 3.47.9 (Dart ^3.13.7).
- Android Studio for Android development, or Xcode on macOS for iOS.
- A [Google Cloud Console](https://console.cloud.google.com/) project.

## Set up Google sign-in

1. In Google Cloud Console, enable **Google Tasks API**.
2. Configure the OAuth consent screen with the app name, support email, and developer contact. Add the scope `https://www.googleapis.com/auth/tasks` and your test accounts for External testing.
3. Under **APIs & Services → Credentials**, create these OAuth clients:

| Client type | Configuration |
| --- | --- |
| Web application | Name: `remindme-web`. Save its client ID as `GOOGLE_WEB_CLIENT_ID`. |
| Android | Package: `chimin.remindme`. Register the SHA-1 of each signing certificate you use. |
| iOS | Bundle ID: `chimin.remindme`. Save the client ID and reversed client ID. |

Use your signing keystore at `secrets/build.keystore`. To read its SHA-1 with the development credentials:

```powershell
keytool -list -v -alias androiddebugkey -keystore ./secrets/build.keystore -storepass android -keypass android
```

Substitute your alias and passwords when using a different key. Android builds use `KEYSTORE_PASSWORD`, `KEY_ALIAS`, and `KEY_PASSWORD` environment variables, defaulting to the development values above.

Create `secrets/build.json`:

```json
{
  "GOOGLE_WEB_CLIENT_ID": "YOUR_WEB_CLIENT_ID.apps.googleusercontent.com"
}
```

For iOS, copy `ios/Flutter/Google.example.xcconfig` to `ios/Flutter/Google.xcconfig` and set `GOOGLE_IOS_CLIENT_ID` and `GOOGLE_IOS_REVERSED_CLIENT_ID`.

Do not commit credentials. Complete Google OAuth verification if required for production use of the Tasks scope.

## Firebase Analytics (Android)

1. In [Firebase Console](https://console.firebase.google.com/), add Android app `chimin.remindme` with Google Analytics enabled and download `google-services.json`.
2. Place it at `android/app/google-services.json` (gitignored). Builds without this file skip the Google Services plugin and run with analytics disabled.
3. Collection runs automatically in Android release builds only. To verify events in debug builds with Firebase DebugView:

```powershell
adb shell setprop debug.firebase.analytics.app chimin.remindme
flutter run -d <device-id> --dart-define-from-file=secrets/build.json --dart-define=ENABLE_ANALYTICS=true
```

Disable DebugView afterwards with `adb shell setprop debug.firebase.analytics.app .none.`.

## Run the app

```powershell
flutter pub get
flutter devices
flutter run -d <device-id> --dart-define-from-file=secrets/build.json
```

For IntelliJ, add `--dart-define-from-file=secrets/build.json` to the Flutter run configuration.

## Analyze and test

```powershell
dart run build_runner build
flutter analyze
flutter test --dart-define=GOOGLE_WEB_CLIENT_ID=test123
```

### Cucumber feature tests

Twenty maintained features cover screens, widgets, models, services, and task grouping. Nine screen and widget features cover login, reminder settings, task editing, task home, widget appearance, color picking, task deletion confirmation, checked menu items, and widget task navigation. Eleven unit features cover 98 cases for task metadata, Android and Flutter Google account providers, authentication, authorized HTTP requests, reminders, background sync scheduling and execution, shared sync logic, task storage and recurrence, and task grouping. The login feature also includes the fresh-install smoke scenario. All Flutter and Patrol feature files live directly in `features/`; each feature's steps and typed scenario context live directly in `features/steps/<feature_basename>/`. Shared runner support lives in `features/steps/scenario_runner.dart`.

Edit the feature and its category steps, then generate and run the ordinary suite. This PowerShell command runs tests only if generation succeeds:

```powershell
dart run build_runner build; if ($LASTEXITCODE -eq 0) { flutter test --dart-define=GOOGLE_WEB_CLIENT_ID=test123 }
```

Ordinary feature runners are generated as `test/features/<feature_basename>_test.dart`. The entire `test/features/` directory is ignored by Git; maintained steps, helpers, screenshot references, and `_FAILED` images remain tracked. Regenerate after cloning or changing a feature, and do not edit generated tests.

To run one generated suite:

```powershell
flutter test test/features/login_screen_test.dart --dart-define=GOOGLE_WEB_CLIENT_ID=test123
```

In IntelliJ, generate first, then run `main()` in the desired generated test file. Set **Additional run args** to `--dart-define=GOOGLE_WEB_CLIENT_ID=test123` and the working directory to the repository root. Rerun generation after feature edits before using an IDE test action.

UI scenarios use `widgetScenario`; model, service, task grouping, and color parsing and formatting scenarios use `unitScenario`. Scenario names follow `{action} should {do what} when {what happen}`. Scenario continuations retain typed local values across Given/When/Then steps, and the Background initializes isolated state and failure cleanup. Font setup and platform mocks stay with their category.

Screenshot paths, references, thresholds, and failed-image behavior remain unchanged. The fresh-install screenshot compares `features/screenshots/login_screen/login_screen_when_newly_installed.png` without replacing it.

## Patrol E2E test (Android, manual only)

Run only when E2E execution is explicitly requested. The test signs in, grants Tasks permission, creates, edits, and deletes a test task, then signs out. It checks changes against Google Tasks and preserves existing account tasks.

### Prepare before every run

1. Start an online, unlocked, English Android 10+ emulator with current Google Play services. Physical devices are not supported.
2. Add a dedicated Google test account to Android. Configure its OAuth access and the files in `secrets/` as described above. Password entry and MFA are not supported.
3. Open [Google Account connections](https://myaccount.google.com/connections) using that account. Select **Remind Me**, choose **Delete all connections** or **Remove access**, and confirm. Repeat before every rerun; fresh Tasks consent is mandatory.
4. Remove any `RemindMe Patrol <run ID>` task left by an interrupted run.

**The launcher erases all local Remind Me app data on the selected emulator.** Sync pending changes first. The Google account and other apps are retained.

### Run the Patrol test

```powershell
flutter pub get
adb devices
dart run tool/run_patrol.dart --device <device-id> --account <test-email> --dart-define-from-file secrets/build.json
```

The launcher generates runners, builds and installs the APKs, and collects screenshots, video, and logs. No separate code generation or global Patrol installation is needed.

Append these options as needed:

| Option | Use |
| --- | --- |
| `--allow-unverified-app` | Handle **Advanced → Go to Remind Me (unsafe)** for an unverified development OAuth project. |
| `--no-video` | Skip recording and encoder checks; still collect screenshots and logs. |
| `--update-goldens` | Create or replace captured golden references for review instead of asserting a visual match. |
| `--help` | Show options without building or running tests. |

Edit `features/e2e.feature` and steps in `features/steps/app_journey/`. Shared Patrol helpers remain in `patrol_test/support/`. The launcher generates `patrol_test/e2e_test.dart`; do not commit generated Patrol runners. Add a blank line before a `When` clause that follows a `Then` clause.

### Review results and troubleshoot

| Output | Location |
| --- | --- |
| Golden references | `features/screenshots/e2e/<2_digits_sequence>_<description>.png` |
| Current captures | `patrol_test/golden/screenshots/` |
| Failed comparisons | `features/screenshots/e2e/*_FAILED.png` |
| Comparison report | `patrol_test/golden/screenshot_comparison.json` |
| Video | `patrol_test/golden/test.mp4` |
| Logs | `patrol_test/golden/device.log`, `instrumentation.txt`, and `recording.txt` |

Keep the reference device's display settings. Normal runs fail for more than 5% differing app pixels, missing references, or changed dimensions; they never replace goldens. Review and commit references after using `--update-goldens`.

Previous run captures, failures, video, and logs are cleared. Copy any evidence you need before rerunning; it may contain account emails and task data.

- **Missing Tasks consent:** revoke Remind Me access again before retrying.
- **Sign-in failure:** check the account email, language, connectivity, and OAuth configuration. For `Unsupported API`, update Google Play services or use a current Google Play emulator image.
- **Recording failure:** use an emulator supporting `screenrecord --time-limit 0`, or add `--no-video`.
- **Interrupted run:** inspect the logs and remove only the test task identified by its run ID before retrying.

Failures return a nonzero exit code. After testing, rebuild/install the normal app with the command in “Run the app.”

## Native Android Cucumber tests

Five features cover 40 native scenarios. Launcher widget visuals are consolidated into four `home_screen_widget` scenarios: pinning with four dated tasks, an empty state, updated appearance, and all date categories. Focused provider assertions and task-editor navigation remain separate. Feature assets live directly in `android/app/src/androidTest/assets/features/`. Kotlin steps and scenario contexts live in `android/app/src/androidTest/kotlin/chimin/remindme/steps/<feature_basename>/`; shared runner configuration and SDK hooks live in `support/`. Each steps instance owns a fresh context per scenario. Dart feature generation and Patrol's `app_journey` remain separate.

Use an unlocked English API 31+ emulator with a launcher supporting widget pinning (API 33+ for the denied-permission case). Cucumber Android requires API 26+. Build the dedicated screenshot fixture for the home-widget and main-activity scenarios, which must never run against a signed-in account:

```powershell
.\android\gradlew.bat -p android :app:assembleDebug :app:assembleDebugAndroidTest '-Ptarget=lib/main_screenshot.dart'
adb -s emulator-5554 install -r build/app/outputs/apk/debug/app-debug.apk
adb -s emulator-5554 install -r build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk
adb -s emulator-5554 shell am instrument -w -e optionsAnnotationPackage chimin.remindme.support -e dryRun true chimin.remindme.test/io.cucumber.android.runner.CucumberAndroidJUnitRunner
adb -s emulator-5554 shell "am instrument -w -e optionsAnnotationPackage chimin.remindme.support -e tags 'not @permission_denied and not @arm_alarm and not @legacy_widget and not @home_screen_widget' chimin.remindme.test/io.cucumber.android.runner.CucumberAndroidJUnitRunner"
```

Use your emulator serial. The dry run must discover all 40 scenarios without undefined steps. Run launcher-widget captures and legacy navigation in separate instrumentation processes to isolate launcher fixtures and collection backends on the test emulator.

```powershell
adb -s emulator-5554 shell am instrument -w -e optionsAnnotationPackage chimin.remindme.support -e tags '@home_screen_widget' chimin.remindme.test/io.cucumber.android.runner.CucumberAndroidJUnitRunner
adb -s emulator-5554 shell am instrument -w -e optionsAnnotationPackage chimin.remindme.support -e tags '@legacy_widget' chimin.remindme.test/io.cucumber.android.runner.CucumberAndroidJUnitRunner
```

Use `-e tags @daily_reminders` for both reminder features, or select `@daily_reminder_scheduler` or `@daily_reminder_task` individually. The other feature tags are `@task_widget_provider`, `@main_activity_screenshot`, and `@home_screen_widget`. For the main-activity feature, exclude `@legacy_widget` in the first invocation and run that tag separately. API-specific scenarios report prerequisite skips on older devices.

Run the permission-denied scenario alone after revoking permission; revoking it during instrumentation kills the process:

```powershell
adb -s emulator-5554 shell pm revoke chimin.remindme android.permission.POST_NOTIFICATIONS
adb -s emulator-5554 shell am instrument -w -e optionsAnnotationPackage chimin.remindme.support -e tags '@permission_denied' chimin.remindme.test/io.cucumber.android.runner.CucumberAndroidJUnitRunner
```

Alarm arming remains opt-in: select `-e tags '@arm_alarm' -e armDailyReminder true`. It verifies that a repeating alarm is scheduled for an upcoming minute and leaves delivery for manual observation with the app closed. This argument also preserves the existing reminder cleanup opt-out. Without it the scenario is skipped.

For lifecycle checks, install the regular debug app on a disposable emulator with a test account, selected list, overdue task and notification permission. Verify one `chimin.remindme.DAILY_REMINDER` entry in the pending alarms section of `adb shell dumpsys alarm` and one registered WorkManager job for the package in `adb shell dumpsys jobscheduler`. Repeat after removing the app from Recents, killing its background process, rebooting and unlocking without opening the app, and force-stopping then reopening. Disconnect the network to check the worker waits for connectivity. Test clearing storage only on a disposable installation and verify the reminder returns after account setup.

Native captures use component subdirectories in app-specific external storage. Pull all captures, including launcher images, into `android/screenshots/<component>/` with:

```powershell
adb -s emulator-5554 pull /sdcard/Android/data/chimin.remindme/files/test_output/golden/. android/screenshots/
```

Patrol still selects `pl.leancode.patrol.PatrolJUnitRunner` through `-Ppatrol-enabled=true`; its Java entry point and Dart journey are unchanged.

## Android screenshots

Use an unlocked English emulator with a launcher supporting widget pinning. Keep the widget on the current home page.

```powershell
.\android\gradlew.bat -p android screenshotTests
```

The default AVD is `RemindMe_Test`. Append `-Pavd=YourAvd` to change it or `-PskipBootWait=true` if already booted.

The task selects `@home_screen_widget` and `@main_activity_screenshot` with the Cucumber runner in separate invocations for launcher widgets, app screens/current navigation, and legacy navigation, captures the task list, add-task screen, and all four launcher widget states, and checks cold/warm navigation through current and legacy widgets using fixture data without Google sign-in. Files are saved to `android/screenshots/<component>/`. Rebuild/install the normal app afterwards.

Use `<page/component>_when_<what_happen>.png` for Flutter and Android screenshots. Store Flutter images under `features/screenshots/<page/component>/`.

Failed native launcher-widget and main-activity scenarios save a diagnostic capture beside the corresponding screenshot as `<reference_name>_FAILED.png`. Failed Flutter and Patrol comparisons save the actual image beside its reference as `<reference_name>_FAILED.png`. Include these images in Git for review. Passing comparisons and golden updates remove stale failure images.

## Update branding assets

Regenerate Android/iOS icons and Play Store images:

```powershell
dart run tool/update_branding.dart
```

The default sources are the existing 1024px iOS icon and `store/google/feature-graphic.png`. To preview without replacing production assets:

```powershell
dart run tool/update_branding.dart --output-dir build/branding-preview
```

Use `--icon-source <path>` and `--feature-source <path>` for different artwork.

## GitHub Actions (CI/CD)

[Release](.github/workflows/release.yml) builds manual APK artifacts and creates draft GitHub releases with signed AABs for tagged versions. [Publish](.github/workflows/publish.yml) uploads approved releases to the Google Play production track and syncs the store listing from `store/google/`.

### Configure secrets

Add these under **Settings → Secrets and variables → Actions**:

| Secret | Value |
| --- | --- |
| `GOOGLE_WEB_CLIENT_ID` | Web OAuth client ID from `secrets/build.json`. |
| `BUILD_KEYSTORE_BASE64` | Base64-encoded release signing keystore. |
| `KEYSTORE_PASSWORD` | Keystore password. |
| `KEY_ALIAS` | Signing key alias. |
| `KEY_PASSWORD` | Signing key password. |
| `GOOGLE_SERVICES_JSON_BASE64` | Base64-encoded `android/app/google-services.json` for Firebase Analytics (required on tagged releases; optional with warning on manual APK builds). |
| `OPENROUTER_API_KEY` | OpenRouter API key for automatic release-note editing with `openrouter/free`. If missing or processing fails, the draft keeps raw commit notes and the job summary warns that they were not processed by an LLM. |
| `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` | Service-account JSON key for `chimin.remindme` with **Release to production, exclude devices, and use Play App Signing** and **Manage store presence** permissions in Play Console. Enable the Google Play Android Developer API for its project. |

Encode the keystore in PowerShell:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes('C:\path\to\release.keystore'))
```

### Publish a version

Complete Play Console setup, upload the first release manually, and use the registered upload key. See the [upload action prerequisites](https://github.com/r0adkll/upload-google-play#readme).

1. **Tag the version.** Push an increasing `v<major>.<minor>.<patch>` tag:

   ```powershell
   git tag v1.2.3
   git push origin v1.2.3
   ```

2. **Review the draft.** **Release** builds a signed AAB using Java 17 and Flutter 3.47.9 with build name `1.2.3` and build number `major × 1000000 + minor × 1000 + patch`. Commit notes since the previous semver tag are polished with OpenRouter (`openrouter/free`) into concise Markdown bullets within 500 Unicode characters (falling back to raw commit notes with a warning in the job summary after up to three attempts). Open the draft from the job summary. Rebuilding a draft overwrites manual edits with freshly generated notes; an already-published tag fails fast and requires a new version.
3. **Approve production.** Edit the draft body to the exact `en-US` Play notes (nonblank, at most 500 characters) and click **Publish release** to approve the upload. Leave the draft unpublished to hold it, or delete it to discard it.
4. **Check the upload.** **Publish** reads the live release body and uploads the attached `app-release.aab` directly to the `production` track with status `completed`. After the upload succeeds, **Publish store listing** syncs the tagged English listing text and artwork from `store/google/` and skips matching images.

| Task | Action |
| --- | --- |
| Fix rejected notes | Edit and save the published release body. Open **Actions → Publish → failed run → Re-run failed jobs**. The retry reads the corrected notes and reuses the attached AAB. |
| Retry a failed listing sync | Open the failed **Publish** run and choose **Re-run failed jobs** to retry the listing job independently. |
| Change notes after a successful upload | Avoid rerunning the completed upload to edit notes. |
| Build a CI APK only | Choose **Actions → Release → Run workflow**, enter `version` (e.g. `1.2.3`), and download `remindme-apk` from the run's artifacts. |

### Google Play listing

Edit [listing.yml](store/google/listing.yml) before tagging a release. The `en-US` listing requires a `title` of up to 30 characters, a `short_description` of up to 80, and a `full_description` of up to 4,000. Use the YAML literal block (`|-`) to preserve paragraphs in the full description.

The [store artwork directory](store/google/) contains `app-icon.png` (512×512) and `feature-graphic.png` (1024×500). Put the complete set of phone screenshots in [store/google/screenshots/](store/google/screenshots/) before tagging the release. Use numbered PNG or JPEG filenames such as `01-tasks.png` and `02-widget.png` to set the display order. An empty screenshot folder preserves the current Play screenshots.
