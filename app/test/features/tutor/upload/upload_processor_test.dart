import 'dart:convert';
import 'dart:typed_data';

import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/features/tutor/upload/upload_processor.dart';
import 'package:dwino_ai/features/tutor/upload/upload_sniffer.dart';
import 'package:dwino_ai/features/tutor/upload/upload_types.dart';
import 'package:flutter_test/flutter_test.dart';

class _Resizer implements ImageResizer {
  final Map<int, int> sizeBySide;
  final calls = <int>[];
  _Resizer(this.sizeBySide);
  @override
  Future<ResizedImage?> resize(Uint8List bytes, {required int maxLongSide}) async {
    calls.add(maxLongSide);
    return ResizedImage(Uint8List(sizeBySide[maxLongSide]!), 'image/png', maxLongSide, maxLongSide);
  }
}

Uint8List _png([int extra = 0]) =>
    Uint8List.fromList([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, ...List.filled(extra, 1)]);
Uint8List _pdf() => Uint8List.fromList(utf8.encode('%PDF-1.7 body'));

void main() {
  const processor = UploadProcessor(maxFileBytes: 1000, requestBudgetBytes: 400);

  test('types are judged by content, not by name', () {
    expect(UploadSniffer.detect(_png()), UploadKind.png);
    expect(UploadSniffer.detect(Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0])), UploadKind.jpeg);
    expect(UploadSniffer.detect(_pdf()), UploadKind.pdf);
    expect(UploadSniffer.detect(Uint8List.fromList(utf8.encode('RIFF....WEBPVP8 '))), UploadKind.webp);
    expect(UploadSniffer.detect(Uint8List.fromList(utf8.encode('\u0000\u0000\u0000\u0018ftypheic'))), UploadKind.heic);
    expect(UploadSniffer.detect(Uint8List.fromList(utf8.encode('héllo, wörld'))), UploadKind.text);
    expect(UploadSniffer.detect(Uint8List.fromList([0, 1, 2, 3, 4, 5])), isNull);
    expect(UploadSniffer.detect(Uint8List(0)), isNull);
  });

  test('validate rejects empty, oversize, unknown and a sixth file', () {
    UploadProblem? problem(PickedUpload f, {int chosen = 0}) {
      try {
        processor.validate(f, alreadyChosen: chosen);
        return null;
      } on UploadException catch (e) {
        return e.problem;
      }
    }

    expect(problem(PickedUpload('a.png', Uint8List(0))), UploadProblem.empty);
    expect(problem(PickedUpload('a.png', _png(2000))), UploadProblem.tooLarge);
    expect(problem(PickedUpload('a.png', Uint8List.fromList([0, 1, 2]))), UploadProblem.unsupported);
    expect(problem(PickedUpload('a.png', _png()), chosen: 5), UploadProblem.tooMany);
    expect(problem(PickedUpload('renamed.txt', _png())), isNull);
  });

  test('a file that fits goes through unchanged', () async {
    final out = await processor.prepare([PickedUpload('a.png', _png(10))]);
    expect(out.single.sentBytes, 18);
    expect((out.single.part as ImagePart).mimeType, 'image/png');
  });

  test('a large image is scaled down step by step until it fits', () async {
    final resizer = _Resizer({2048: 900, 1536: 500, 1024: 300, 768: 100, 512: 50});
    final p = UploadProcessor(resizer: resizer, maxFileBytes: 5000, requestBudgetBytes: 400);
    final out = await p.prepare([PickedUpload('big.png', _png(900))]);
    expect(resizer.calls, [2048, 1536, 1024]);
    expect(out.single.sentBytes, 300);
  });

  test('an image that never fits is an error', () async {
    final resizer = _Resizer({2048: 900, 1536: 900, 1024: 900, 768: 900, 512: 900});
    final p = UploadProcessor(resizer: resizer, maxFileBytes: 5000, requestBudgetBytes: 400);
    expect(
      () => p.prepare([PickedUpload('big.png', _png(900))]),
      throwsA(isA<UploadException>().having((e) => e.problem, 'problem', UploadProblem.overBudget)),
    );
  });

  test('text is cut to its share and marked as quoted data', () async {
    final out = await processor.prepare([PickedUpload('n.txt', Uint8List.fromList(utf8.encode('x' * 600)))]);
    final text = (out.single.part as TextPart).text;
    expect(out.single.sentBytes, 400);
    expect(text, contains('quoted data'));
    expect(text, contains('cut to fit'));
  });

  test('a PDF over its share cannot be reduced', () async {
    final big = Uint8List.fromList([..._pdf(), ...List.filled(500, 32)]);
    expect(() => processor.prepare([PickedUpload('a.pdf', big)]), throwsA(isA<UploadException>()));
  });

  test('video bytes reduce the share of the files', () async {
    expect(
      () => processor.prepare([PickedUpload('a.png', _png(300))], reservedBytes: 300),
      throwsA(isA<UploadException>()),
    );
  });
}
