import 'package:dwino_ai/core/models/model_downloader.dart';
import 'package:http/http.dart' as http;

/// GET with an optional `Range` header over the app's HTTP client (cronet, cupertino, fetch).
class HttpRangeFetcher implements RangeFetcher {
  final http.Client client;
  HttpRangeFetcher(this.client);

  @override
  Future<FetchResponse> open(Uri url, {int? start}) async {
    final request = http.Request('GET', url);
    if (start != null) request.headers['Range'] = 'bytes=$start-';
    final response = await client.send(request);
    return FetchResponse(response.statusCode, response.stream);
  }
}
