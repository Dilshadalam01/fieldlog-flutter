# FieldLog

FieldLog is an offline-first Flutter app for field agents who visit small shops in areas with unreliable connectivity. Agents can save a visit immediately, see what is still outstanding and retry an upload without re-entering the details.

<p align="center">
  <a href="https://drive.google.com/file/d/1t9z2UuOt8kmYKqkhhtKW_2-M8Fthkiyv/view?usp=sharing">
    <img src="https://img.shields.io/badge/Watch%20App%20Demo-0F766E?style=for-the-badge&logo=googledrive&logoColor=white" alt="Watch FieldLog App Demo" height="42" />
  </a>
  &nbsp;&nbsp;
  <a href="https://drive.google.com/file/d/1UGmSxDWb8aAG2VewcfpHZDCu882dEo-l/view?usp=sharing">
    <img src="https://img.shields.io/badge/Download%20APK-15803D?style=for-the-badge&logo=android&logoColor=white" alt="Download FieldLog Android APK" height="42" />
  </a>
</p>

<p align="center">
  <strong>Try FieldLog yourself</strong><br/>
  Watch the demo or download the Android APK to explore offline visit logging, local storage and synchronization.
</p>

| Today's visits | Log visit | Failed upload | Successful retry |
| --- | --- | --- | --- |
| <img src="docs/screenshots/today-visits.png" width="230" alt="Two visits recorded and synced"> | <img src="docs/screenshots/log-visit.png" width="230" alt="Order placed at Sharma General Store with a delivery note"> | <img src="docs/screenshots/sync-failed.png" width="230" alt="The visit remains visible with a Retry action"> | <img src="docs/screenshots/sync-success.png" width="230" alt="All three visits synced with none outstanding"> |

[Download the 46-second repository demo (MP4)](docs/fieldlog-demo.mp4)

An automated Flutter run captured these screens and the repository demo using fictional shops and an isolated Hive database. Follow Sharma General Store from form entry through a failed upload and a successful manual retry. The capture excludes device notifications and camera access.

Built for the **Works without signal** take-home assignment, FieldLog uses a local upload simulator so reviewers can reproduce failures without a backend. **Synced** means the simulator acknowledged the visit. The only durable copy remains on the device.

## Getting started

### Install the Android APK

You can install FieldLog directly on Android without the Flutter SDK or Android Studio.

1. Select **Download APK** above and download the file from Google Drive.
2. Open the downloaded APK on your Android device.
3. If prompted, allow installation from that source only if you trust the downloaded file.
4. Tap **Install**, then open FieldLog.

### Run from source

Use Flutter stable with the Android SDK and an emulator or phone. The verified Android build targets API 36 and requires API 24 or later. For iOS, use macOS with Xcode and an iOS 15 or later simulator or device. Use a physical device to test camera capture.

The project declares Dart `^3.13.0`. The checked-in lockfile requires Dart 3.14.0 or later within Dart 3 and Flutter 3.47.0 or later. Verification used **Flutter 3.50.3 stable and Dart 3.14.3**.

```sh
git clone https://github.com/Dilshadalam01/fieldlog-flutter.git
cd fieldlog-flutter
flutter pub get
flutter run
```

With a configured device, **`flutter run`** is the normal launch command. If Flutter lists several devices, run `flutter devices` and pass the chosen ID to `flutter run -d <device-id>`. No API keys, environment files, code generation or server setup are required.

## Using FieldLog

- **Today's visits** shows the current local date, total, synced and outstanding counts, and the newest visits first. The list updates from Hive and refreshes its calendar day at local midnight and on resume.
- **Log visit** requires a nonblank shop name and an explicit outcome of **Order placed**, **No order** or **Shop closed**. Notes are optional. The form prevents duplicate submissions and keeps entered values after a failed save.
- **Optional extras** include one shop-front photo per visit and automated tests for persistence, upload failure and retry.

## How to reproduce a failed sync

```sh
flutter run --dart-define=FIELDLOG_SYNC=once
```

1. Save a new visit. The form closes after local persistence. The first upload fails after about 900 ms.
2. Tap **Retry** on the failed card within five seconds, or leave the app open for automatic recovery. The same visit should become **Synced**.
3. Close and reopen the app on the same device without uninstalling it. Check that today's visit and note remain visible.

For persistent failure, stop the app and run `flutter run --dart-define=FIELDLOG_SYNC=fail`. Let a new visit exhaust its retries. Relaunch with plain `flutter run` and tap **Retry**. Changing modes requires a new run. Airplane mode does not affect the local simulator.

| Persisted status | Meaning |
| --- | --- |
| Pending | Saved locally and waiting for upload |
| Syncing | An attempt started and has no recorded result yet |
| Synced | The fake endpoint acknowledged the visit |
| Failed | The attempt failed or timed out. The visit remains available for retry |

## Offline storage and retry

Hive is the source of truth. Each record in the `visits` box uses its UUID as the key. The mapper stores timestamps as UTC microseconds and enum names as strings. The UI uses local time.

```mermaid
flowchart TD
    Form[Validate input and generate UUID] --> Photo[Copy photo if selected]
    Photo --> Save[Save pending visit in Hive]
    Photo -->|Copy fails| Draft[Keep form for correction]
    Save -->|Write fails| Draft
    Save -->|Saved| Confirm[Return to today's visits]
    Save -->|Saved| Queue[Run sync asynchronously]
    Queue --> Sending[Persist syncing]
    Sending --> Upload[Call fake endpoint]
    Upload -->|Acknowledged| Done[Persist synced]
    Upload -->|Failure or timeout| Failed[Persist failed and retry metadata]
    Failed -->|Eligible or manual retry| Queue
```

[VisitSyncService](lib/features/visits/domain/services/visit_sync_service.dart) processes outstanding visits across **all dates**, sequentially. Startup, resume, successful saves and scheduled deadlines trigger a scan. Overlapping triggers share one worker. A new save during an upload requests another scan. Synced visits are skipped.

A request times out after 10 seconds. The first three failures schedule retries after **5, 15 and 30 seconds** respectively. Each failed attempt, including a manual one, increments the count. After four failures, only manual retry remains. Hive retains the count, deadline, last attempt, error and successful sync time across launches.

One foreground timer tracks the earliest deadline. **Retry all** handles multiple failures today. **Retry earlier visits** handles older failures. An interrupted Syncing record is replayed with its original UUID. Within the running process, the service reuses an outstanding or successful request until the local success write completes.

## Photos

Tap **Take photo** and allow camera access. Preview, retake or remove the photo before saving. Cancelling a retake preserves the previous selection. If copying fails, retry or remove the photo and save without it.

Camera output may be temporary. FieldLog copies it into private application support storage under `visit_photos/` with a UUID-based filename. Hive stores a relative reference so the app can resolve it against the current directory. Older records without a reference and missing images use the shop icon. Tap a thumbnail to enlarge it.

## Architecture and technical decisions

The two screens share one Flutter codebase. Grouping the visit feature by layer keeps the save and retry paths together. Constructors and providers supply the repository, upload gateway, camera callback, photo storage and clock, allowing tests to control failures and time.

```mermaid
flowchart LR
    subgraph Presentation
        TodayPage --> TodayCubit
        LogVisitPage --> LogVisitCubit
    end
    subgraph Domain
        VisitSyncService --> VisitRepository
        VisitSyncService --> VisitRemote
        PhotoStorage
    end
    TodayCubit --> VisitRepository
    TodayCubit --> VisitSyncService
    LogVisitCubit --> VisitRepository
    LogVisitCubit --> PhotoStorage
    LocalVisitRepository -. implements .-> VisitRepository
    LocalVisitRepository --> VisitLocalSource
    VisitLocalSource --> Hive
    FakeVisitRemote -. implements .-> VisitRemote
    LocalPhotoStorage -. implements .-> PhotoStorage
```

| Technology | Project role |
| --- | --- |
| Flutter, Dart, Material 3 (`material_ui`) | Shared mobile UI, theme and accessible controls |
| `flutter_bloc`, Equatable | Cubits express form and list transitions with immutable, comparable states |
| Hive, `hive_flutter` | Local key-value records and reactive updates without relational joins |
| `uuid`, `intl` | Stable visit identity and readable local dates and times |
| `image_picker`, `path_provider`, `path` | Camera capture and persistent file management |
| `flutter_test` | Unit, storage and widget tests with controlled dependencies |

```text
lib/
  main.dart                  App startup and Hive initialization
  app.dart                   Providers, theme and home page
  core/theme/
  features/visits/
    domain/                  Entities, enums, contracts and sync policy
    data/                    Data sources, mapper, repository and photo services
    presentation/            Cubits, pages and reusable widgets
test/
  features/visits/           Data, domain and presentation tests
  helpers/                   In-memory test dependencies
docs/
  screenshots/
  fieldlog-demo.mp4
```

## Verification

```sh
flutter analyze
flutter test
flutter test test/features/visits/domain/visit_sync_service_test.dart
flutter test --coverage
flutter build apk --debug
```

The submission check found **no analyzer issues**. **40 tests passed, 0 failed, 0 skipped**. The Android debug APK built successfully.

| Area | Tests | Examples |
| --- | ---: | --- |
| Sync service | 11 | Failed uploads, successful retries, concurrent triggers, late acknowledgements and recovery |
| Data and photos | 9 | Hive close and reopen, legacy records, corrupt data, permanent copies after cache removal |
| Cubits | 10 | Validation, duplicate submissions, storage errors, photo cancellation and local date boundaries |
| Widgets and lifecycle | 10 | Narrow layouts, retry actions, timer resumption, thumbnail dialog and missing images |

The Android app has launched on a physical device. Storage tests reopen isolated databases. They do not verify a phone restart. Native camera behaviour and iOS execution remain unverified.

## Known limitations

- The simulator acknowledges metadata only. It provides no remote backup or photo transfer. Clearing app data or uninstalling can remove local records and photos.
- Background delivery is not guaranteed. Missed retries are reconsidered on resume.
- Android can terminate the app during capture. FieldLog checks for interrupted captures and asks for a retake because it cannot safely associate a recovered photo with an unsaved draft.

## What I would improve with more time

I would start with an idempotent remote API. A server can store a visit while its acknowledgement is lost. The client then retries. A server-side uniqueness constraint on the visit UUID would let it return the existing result without creating a second record. The current simulator remembers accepted IDs only for its process lifetime.

I would then add authenticated photo transfer with independent retry tracking and test process termination and recovery on physical devices.

## Development with Codex

Codex assisted with breaking down the assignment, designing the feature boundaries, implementing the Flutter screens, Hive persistence and synchronization, writing regression tests, and preparing this documentation and demo.
