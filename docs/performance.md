# Performance budgets and how to measure them

Requirement 40 sets the budgets. Run each measurement on the reference mid-range 2022 device in a release or profile
build, before each release, and write the result in the table at the end.

## Measuring aid

Start the app with `--dart-define=PERF_PROBE=true` (profile or release). Every minute it logs one line with numbers only:

```
perfSample minutes=12 frames=3590 slowPermille=8 worstMs=41 rssMb=312
```

- `slowPermille` is the share of frames over 16.7 ms, in thousandths (10 means 1%).
- `rssMb` is the resident memory (Android, iOS and macOS; the web cannot read it).

The probe is off in every other build and never sends anything off the device.

## Budgets and procedure

| Budget (requirement) | Procedure |
|---|---|
| Interactive first screen under 3 s with a cached session (40.1) | Cold start, signed in, airplane mode off. Time from process start to the home screen: `flutter run --profile --trace-startup`, read `timeToFirstFrameMicros`. |
| Under 1% slow frames while scrolling lists, under 5% during a Tutor reply (40.2) | PERF_PROBE build. Scroll a list of 100 sessions for 2 minutes, then play 5 Tutor replies. Read `slowPermille`. |
| Drawing at 55 frames per second or more (21.9) | Draw on the board for 1 minute with a stylus or finger, in the DevTools performance overlay. |
| Session screen under 400 MB resident, growth under 10% in 60 minutes (40.3) | PERF_PROBE build. Hold a session open for 60 minutes with a Tutor turn every 3 minutes. Compare `rssMb` of minute 5 and minute 60. |
| Idle under 10% of one CPU core with the microphone unmuted (40.4) | Android Studio or Xcode profiler on an open session with no speech for 5 minutes. |
| Under 15 percentage points of battery per hour in a voice session (40.5) | Fully charged device, medium brightness, a 30-minute continuous voice session, doubled. |
| First web route under 6 MB compressed (40.6) | `flutter build web --release`, then compress `main.dart.js` and the files the first route loads (the sqlite3 wasm, the db worker and model files load later). |
| VAD and Turn_Detector released 60 s after the last session closes (40.8) | Covered by unit tests of `IdleResource`; confirm in the log once on a device. |
| Firestore reads under 150 documents per active user per day (40.13) | Firebase usage dashboard, production project, weekly. |

## Results

| Release | Device | First screen | Slow frames (scroll / reply) | Memory (5 min / 60 min) | Battery per hour | Notes |
|---|---|---|---|---|---|---|
| | | | | | | |
