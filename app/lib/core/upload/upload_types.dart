// Uploaded files of a Student_Turn: types, problems and limits (Requirement 28). Pure Dart.
import 'dart:typed_data';

import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';

/// The file types the Tutor accepts (Requirement 28.4).
enum UploadKind {
  pdf('application/pdf'),
  text('text/plain'),
  png('image/png'),
  jpeg('image/jpeg'),
  webp('image/webp'),
  heic('image/heic');

  final String mime;
  const UploadKind(this.mime);

  bool get isImage => this == png || this == jpeg || this == webp || this == heic;
}

/// Why a file cannot be sent. The screen maps each to a plain-language message.
enum UploadProblem {
  /// Larger than the upload limit (45 MB by default).
  tooLarge,

  /// More than 5 files on one turn.
  tooMany,

  /// Not a PDF, plain text, PNG, JPEG, WebP or HEIC file, judged by its content.
  unsupported,

  /// The file has no content.
  empty,

  /// Still too large for one request after reduction.
  overBudget,
}

class UploadException implements Exception {
  final UploadProblem problem;
  final String fileName;
  const UploadException(this.problem, this.fileName);
}

/// Files a turn can carry (Requirement 28.3).
const int kMaxUploadsPerTurn = 5;

/// What one request may carry as inline data in total, videos and files together, before base64 growth. The
/// request ceiling is about 20 MB once encoded (Open Item 7 of the design confirms it), and base64 adds a third.
const int kRequestInlineBudgetBytes = 15 * 1024 * 1024;

/// A file the Student chose.
class PickedUpload {
  final String name;
  final Uint8List bytes;
  const PickedUpload(this.name, this.bytes);
}

/// A file ready to send.
class PreparedUpload {
  final String name;
  final UploadKind kind;
  final PromptPart part;

  /// What the part carries after reduction, in bytes.
  final int sentBytes;
  const PreparedUpload({required this.name, required this.kind, required this.part, required this.sentBytes});

  UploadInfo get info => UploadInfo(name: name, mime: kind.mime, sizeBytes: sentBytes);
}
