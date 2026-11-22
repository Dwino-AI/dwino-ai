// Native spool in the temporary directory. Frames are compressed in a background isolate (Requirement 23.7).
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/capture/png_codec.dart';
import 'package:dwino_ai/features/tutor/capture/spool/turn_spool.dart';
import 'package:path_provider/path_provider.dart';

/// The prefix that start-up cleaning removes (Requirement 23.8).
const String kTurnTempPrefix = 'dwino_turn_';

Future<TurnSpool> createTurnSpool() async {
  final temp = await getTemporaryDirectory();
  final dir = Directory('${temp.path}/${kTurnTempPrefix}spool_${DateTime.now().microsecondsSinceEpoch}');
  await dir.create(recursive: true);
  return FileTurnSpool(dir);
}

class FileTurnSpool implements TurnSpool {
  static const int _secondBytes = 32000;
  final Directory dir;
  int _steps = 0;
  Future<void> _writes = Future.value();

  FileTurnSpool(this.dir);

  File get _audio => File('${dir.path}/audio.pcm');
  File _frame(int i) => File('${dir.path}/frame_$i.png');

  @override
  int get steps => _steps;

  @override
  Future<void> add(Uint8List rgba, int width, int height, Uint8List pcmSecond) {
    if (pcmSecond.length != _secondBytes) throw ArgumentError.value(pcmSecond.length, 'pcmSecond');
    final index = _steps++;
    final pcm = Uint8List.fromList(pcmSecond);
    // Writes are chained so audio lands in step order.
    return _writes = _writes.then((_) async {
      final png = await _encodeOffThread(rgba, width, height);
      await _frame(index).writeAsBytes(png, flush: false);
      await _audio.writeAsBytes(pcm, mode: FileMode.append, flush: false);
    });
  }

  @override
  Stream<SpoolStep> read({required int width, required int height}) async* {
    await _writes;
    final audio = await _audio.open();
    try {
      for (var i = 0; i < _steps; i++) {
        final bytes = await _frame(i).readAsBytes();
        final rgba = await _decodeOffThread(bytes, width, height);
        await audio.setPosition(i * _secondBytes);
        yield (rgba: rgba, pcm: await audio.read(_secondBytes));
      }
    } finally {
      await audio.close();
    }
  }

  // Static so the isolate closures capture only their arguments, never this spool.
  static Future<Uint8List> _encodeOffThread(Uint8List rgba, int width, int height) =>
      Isolate.run(() => SpoolPng.encode(rgba, width, height));

  static Future<Uint8List> _decodeOffThread(Uint8List png, int width, int height) =>
      Isolate.run(() => decodeSpoolFrame(png, width, height));

  @override
  Future<void> dispose() async {
    try {
      await _writes;
    } on Object {
      // a failed write still leaves the directory to delete
    }
    try {
      if (await dir.exists()) await dir.delete(recursive: true);
    } on Object {
      // removed by the start-up cleaning
    }
  }
}
