import 'dart:convert';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kDebugMode, kIsWeb;

import 'package:dwino_ai/core/models/model_downloader.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';

/// Id of the Local_TTS voice pack (Phonon) in the Remote_Config manifest.
const String kPhononModelId = 'phonon_int8.litertlm';

/// Build-time override of Model_Pack URLs for testing: a JSON object of file id to URL, passed as
/// `--dart-define=MODEL_URL_OVERRIDES='{"silero_vad.onnx":"http://localhost:8000/silero_vad.onnx"}'`.
const String kModelUrlOverrides = String.fromEnvironment('MODEL_URL_OVERRIDES');

/// Local model server URLs for development (`app/models/startserver.sh`), one dart-define per file:
/// `--dart-define=SILERO_VAD_LOCAL_URL=http://localhost:8765/silero_vad.onnx`. Read in debug builds only; a release
/// build never looks at them, so the production URLs are always used there.
const Map<String, String> _localUrlDefines = {
  'silero_vad.onnx': String.fromEnvironment('SILERO_VAD_LOCAL_URL'),
  'smart-turn-v3.2-int8.onnx': String.fromEnvironment('SMART_TURN_LOCAL_URL'),
  kPhononModelId: String.fromEnvironment('PHONON_LOCAL_URL'),
  'embeddinggemma-2-text-vision-440m.litertlm': String.fromEnvironment('EMBEDDINGGEMMA_LOCAL_URL'),
};

/// The address an Android emulator uses for the host machine: `localhost` there is the emulator itself.
const String kAndroidEmulatorHost = '10.0.2.2';

bool get _isAndroidApp => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// The local server URL of each file that has one set, or none outside debug mode. On Android a `localhost` or
/// `127.0.0.1` host becomes [kAndroidEmulatorHost], so the same define works on the emulator. A physical Android
/// device needs the LAN address of the computer in the define instead.
Map<String, String> localModelUrls({
  bool debug = kDebugMode,
  bool android = false,
  Map<String, String> defines = _localUrlDefines,
}) => {
  if (debug)
    for (final e in defines.entries)
      if (e.value.trim().isNotEmpty) e.key: _forPlatform(e.value.trim(), android: android),
};

String _forPlatform(String url, {required bool android}) {
  if (!android) return url;
  final uri = Uri.tryParse(url);
  if (uri == null || (uri.host != 'localhost' && uri.host != '127.0.0.1')) return url;
  return uri.replace(host: kAndroidEmulatorHost).toString();
}

/// The Remote_Config `modelPack` list as download specs. Checksums and sizes always come from Remote_Config; only
/// the URL can be overridden (Requirement 30.1, 30.2). A malformed override string is ignored.
List<ModelSpec> modelSpecs(
  List<ModelPackFile> pack, {
  String overrides = kModelUrlOverrides,
  Map<String, String>? local,
}) {
  final localUrls = local ?? localModelUrls(android: _isAndroidApp);
  var urls = <String, String>{};
  if (overrides.isNotEmpty) {
    try {
      final decoded = jsonDecode(overrides);
      if (decoded is Map) urls = {for (final e in decoded.entries) '${e.key}': '${e.value}'};
    } on FormatException {
      // Fall back to the Remote_Config URLs.
    }
  }
  return [
    for (final f in pack)
      ModelSpec(
        id: f.id,
        url: Uri.parse(localUrls[f.id] ?? urls[f.id] ?? f.url),
        sha256: f.sha256,
        sizeBytes: f.sizeBytes,
        required: f.required,
      ),
  ];
}
