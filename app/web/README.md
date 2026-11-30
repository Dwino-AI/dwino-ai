# Local web runtimes (development only)

The browser runtimes of the on-device models normally load from their CDNs. For fast development, copies live in
this folder (git-ignored, so each developer fetches them) and are used when the app runs with
`--dart-define=LOCAL_WEB_RUNTIMES=true` (set in `.vscode/launch.json`). Without the define the CDNs are used, as in production.

| Folder | What | Used by |
| --- | --- | --- |
| `mediapipe/@mediapipe/tasks-audio@1.2.3/` | MediaPipe audio runtime (Phonon text-to-speech) | `mediapipe_audio` |
| `mediapipe/@mediapipe/tasks-retrieval@1.2.3/` | MediaPipe retrieval runtime (embedder) | `mediapipe_retrieval` |
| `onnxruntime/` | `ort.min.js`, `ort-wasm-simd-threaded.jsep.mjs` and `.wasm` (onnxruntime-web 1.30.0) | `flutter_onnxruntime` (VAD, Smart Turn) |

See `lib/core/utils/web_runtimes*.dart` for how the define is read.

## Updating

- MediaPipe: after a `mediapipe_*` upgrade run, from `app/`: `dart run mediapipe_core:web_runtime web/mediapipe`
  (it verifies the pinned hashes). Delete the old version folders.
- onnxruntime-web: download `onnxruntime-web-<version>.tgz` from npm and copy `dist/ort.min.js` and
  `dist/ort-wasm-simd-threaded.jsep.{mjs,wasm}` into `onnxruntime/`. Keep the version in sync with the plugin.
