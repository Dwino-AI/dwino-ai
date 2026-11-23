import 'dart:convert';

import 'package:dwino_ai/core/models/model_downloader.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';

/// Id of the Local_TTS voice pack (Phonon) in the Remote_Config manifest.
const String kPhononModelId = 'phonon_int8.litertlm';

/// Build-time override of Model_Pack URLs for testing: a JSON object of file id to URL, passed as
/// `--dart-define=MODEL_URL_OVERRIDES='{"silero_vad.onnx":"http://localhost:8000/silero_vad.onnx"}'`.
const String kModelUrlOverrides = String.fromEnvironment('MODEL_URL_OVERRIDES');

/// The Remote_Config `modelPack` list as download specs. Checksums and sizes always come from Remote_Config; only
/// the URL can be overridden (Requirement 30.1, 30.2). A malformed override string is ignored.
List<ModelSpec> modelSpecs(List<ModelPackFile> pack, {String overrides = kModelUrlOverrides}) {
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
        url: Uri.parse(urls[f.id] ?? f.url),
        sha256: f.sha256,
        sizeBytes: f.sizeBytes,
        required: f.required,
      ),
  ];
}
