import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dwino_ai/core/models/model_downloader.dart';

/// Serves [source]. [cuts] lists, per request, after how many body bytes the connection drops (null: no drop).
class FakeFetcher implements RangeFetcher {
  final Uint8List source;
  final bool supportsRange;
  final List<int?> cuts;
  final int chunkSize;
  int requests = 0;
  int bytesServed = 0;
  final List<int?> starts = [];

  FakeFetcher(this.source, {this.supportsRange = true, this.cuts = const [], this.chunkSize = 7});

  @override
  Future<FetchResponse> open(Uri url, {int? start}) async {
    final cut = requests < cuts.length ? cuts[requests] : null;
    requests++;
    starts.add(start);
    final from = supportsRange ? (start ?? 0) : 0;
    final status = supportsRange && start != null ? 206 : 200;
    if (from > source.length) return FetchResponse(416, const Stream.empty());
    Stream<List<int>> body() async* {
      var sent = 0;
      for (var i = from; i < source.length; i += chunkSize) {
        var end = i + chunkSize > source.length ? source.length : i + chunkSize;
        if (cut != null && sent + (end - i) > cut) {
          end = i + (cut - sent);
          if (end > i) {
            bytesServed += end - i;
            yield source.sublist(i, end);
          }
          throw StateError('connection dropped');
        }
        sent += end - i;
        bytesServed += end - i;
        yield source.sublist(i, end);
      }
    }

    return FetchResponse(status, body());
  }
}

String sha256Of(List<int> bytes) => sha256.convert(bytes).toString();

Uint8List bytesOf(int n, [int seed = 1]) => Uint8List.fromList([for (var i = 0; i < n; i++) (i * 31 + seed) & 0xff]);
