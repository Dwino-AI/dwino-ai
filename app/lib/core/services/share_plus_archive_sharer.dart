import 'package:dwino_ai/core/services/account_data_services.dart';
import 'package:share_plus/share_plus.dart';

/// Offers the archive through the platform share sheet; on the web the browser downloads it.
class SharePlusArchiveSharer implements ArchiveSharer {
  const SharePlusArchiveSharer();
  @override
  Future<void> share(ExportArchive archive) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(archive.bytes, mimeType: 'application/zip', name: archive.fileName)],
        fileNameOverrides: [archive.fileName],
      ),
    );
  }
}
