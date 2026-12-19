# fieldlog

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
# fieldlog-flutter
An offline-first Flutter application for field agents to log shop visits, persist data locally, and reliably sync visits with automatic and manual retries. Built using Clean Architecture, Cubit, and Hive.

## Offline sync demo

Run on an Android or iOS device with Flutter stable. The local fake API uses the
visit UUID as its idempotency key and waits 900 ms per request. It sends no data
off the device. Airplane mode does not change its behavior.

| Command | Behavior for new visits |
| --- | --- |
| `flutter run` | Succeeds on the first attempt |
| `flutter run --dart-define=FIELDLOG_SYNC=once` | Fails once per visit, then succeeds |
| `flutter run --dart-define=FIELDLOG_SYNC=fail` | Fails every attempt |

Stop and rerun the app to change modes. Keep the same installation and app data.

1. Start in `once` mode and save a visit. The form closes after the Hive write.
   The card shows Syncing, Failed, and then Synced after an automatic retry.
2. Run in `fail` mode and add two visits. Try Retry on a card or Retry all for
   today's failures. Failed visits from earlier dates have a separate group action.
3. Leave a new failed visit alone. After the initial failure, retries wait 5, 15
   and 30 seconds respectively. A 10-second request timeout counts as a failure.
   Each failure, including a manual attempt, increments the persisted retry count.
   After four failures only manual attempts remain.
4. Close and reopen in the same mode. Check the same shop, note and status.
   Restarting preserves the retry deadline and budget. To recover an exhausted
   visit, relaunch with the default command and tap Retry.
5. To simulate an interruption, terminate the app during Syncing and reopen.
   FieldLog replays the record with the same UUID. The fake remembers accepted
   IDs only for the current process. There is no persistent remote server.

Hive remains the source of truth. Startup, resume and successful local saves
trigger a sequential queue across all dates. One foreground timer handles
the next deadline. There is no operating-system background job.

Run `flutter analyze` and `flutter test` for static and automated checks.

## Optional shop photo

On Log visit, tap **Take photo** to use the camera. Retake or remove the
preview before saving. The photo is optional. If camera access is denied,
you can still save the visit. Tap a saved thumbnail to enlarge it.

FieldLog copies the camera file into private application support storage under
`visit_photos/` before writing its relative reference to Hive. Missing files
fall back to the shop icon. The fake API simulates visit metadata only and
never transfers image bytes. Photos remain on this device and may be lost
when app data is cleared or the app is uninstalled.

Android can terminate the app during camera capture. FieldLog checks for
interrupted captures on startup and asks you to retake the photo. It does
not restore an unsaved draft or attach a recovered image to another visit.
