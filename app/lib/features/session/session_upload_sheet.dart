// The upload sheet: a grid of the files chosen for the next turn, with preview, remove and a picker (Requirement 28).
import 'package:dwino_ai/core/data/models/session_event.dart' show UploadInfo;
import 'package:dwino_ai/core/design/spooky/spooky_shapes.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/utils/byte_format.dart';
import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/features/tutor/session/tutor_session_runtime.dart';
import 'package:dwino_ai/core/upload/upload_types.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Types the picker offers. The content is checked again from its bytes, not its extension (Requirement 28.5).
const List<String> kPickableExtensions = ['pdf', 'txt', 'png', 'jpg', 'jpeg', 'webp', 'heic'];

/// The plain-language message of an upload problem.
String uploadProblemMessage(Translations t, UploadException e) => switch (e.problem) {
  UploadProblem.tooLarge => t.session.uploadTooLarge(name: e.fileName),
  UploadProblem.tooMany => t.session.uploadTooMany,
  UploadProblem.unsupported => t.session.uploadUnsupported(name: e.fileName),
  UploadProblem.empty => t.session.uploadEmptyFile(name: e.fileName),
  UploadProblem.overBudget => t.session.uploadOverBudget(name: e.fileName),
};

Future<void> showUploadSheet(BuildContext context, TutorSessionRuntime runtime) => AdaptiveSheet.show<void>(
  context: context,
  title: context.tr.session.uploadTitle,
  builder: (_) => UploadSheetContent(runtime: runtime),
);

class UploadSheetContent extends StatefulWidget {
  final TutorSessionRuntime runtime;
  const UploadSheetContent({super.key, required this.runtime});

  @override
  State<UploadSheetContent> createState() => _UploadSheetContentState();
}

class _UploadSheetContentState extends State<UploadSheetContent> {
  String? _error;
  bool _busy = false;

  Future<void> _choose() async {
    final t = context.tr;
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: kPickableExtensions);
      for (final f in files) {
        await widget.runtime.addUpload(PickedUpload(f.name, await f.readAsBytes()));
      }
    } on UploadException catch (e) {
      _error = uploadProblemMessage(t, e);
    } on Object {
      _error = t.session.uploadFailed;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr.session;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.uploadHint, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: DwinoSpacing.lg),
        ValueListenableBuilder<List<ChosenUpload>>(
          valueListenable: widget.runtime.uploads,
          builder: (context, files, _) => files.isEmpty
              ? Text(t.uploadEmpty, style: Theme.of(context).textTheme.bodySmall)
              : ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: SingleChildScrollView(
                    child: Wrap(
                      spacing: DwinoSpacing.md,
                      runSpacing: DwinoSpacing.md,
                      children: [
                        for (var i = 0; i < files.length; i++)
                          _FileTile(file: files[i], onRemove: () => widget.runtime.removeUpload(i)),
                      ],
                    ),
                  ),
                ),
        ),
        if (_error != null) ...[
          const SizedBox(height: DwinoSpacing.md),
          StatusBanner(kind: StatusKind.danger, message: _error!),
        ],
        const SizedBox(height: DwinoSpacing.lg),
        Wrap(
          alignment: .spaceBetween,
          children: [
            PrimaryButton(label: t.uploadChoose, loading: _busy, onPressed: _busy ? null : _choose),
            PrimaryButton(label: t.done, loading: _busy, onPressed: () => context.pop()),
          ],
        ),
        // Files already sent in this session. Only their metadata is kept (Requirement 28.11).
        ValueListenableBuilder(
          valueListenable: widget.runtime.tutor.state,
          builder: (context, _, _) {
            final sent = widget.runtime.tutor.sentUploads;
            if (sent.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: DwinoSpacing.xl),
                Semantics(header: true, child: Text(t.uploadSentTitle, style: Theme.of(context).textTheme.titleSmall)),
                const SizedBox(height: DwinoSpacing.sm),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 160),
                  child: SingleChildScrollView(
                    child: Wrap(
                      spacing: DwinoSpacing.sm,
                      runSpacing: DwinoSpacing.sm,
                      children: [for (final u in sent) SentFileChip(info: u)],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _FileTile extends StatelessWidget {
  final ChosenUpload file;
  final VoidCallback onRemove;
  const _FileTile({required this.file, required this.onRemove});

  static const double _size = 112;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final t = context.tr.session;
    final image = file.prepared.kind.isImage && file.prepared.kind != UploadKind.heic;
    return SizedBox(
      width: _size,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipPath(
                clipper: context.isSpooky
                    ? const ShapeBorderClipper(shape: JaggedBorder(chamfer: 8, toothDepth: 5, toothWidth: 16))
                    : ShapeBorderClipper(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DwinoRadius.sm)),
                      ),
                child: Container(
                  width: _size,
                  height: _size,
                  color: colors.surfaceSunken,
                  child: image
                      ? Image.memory(
                          file.picked.bytes,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(Symbols.image),
                        )
                      : Icon(file.prepared.kind == UploadKind.pdf ? Symbols.picture_as_pdf : Symbols.description),
                ),
              ),
              Positioned(
                top: 0,
                right: 0,
                child: IconAction(
                  icon: Symbols.close,
                  tooltip: t.uploadRemove(name: file.picked.name),
                  onPressed: onRemove,
                ),
              ),
            ],
          ),
          const SizedBox(height: DwinoSpacing.xs),
          Text(
            file.picked.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium,
          ),
          Text(formatBytes(file.prepared.sentBytes), style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// A file that was sent with a Student_Turn: an icon for its type, its name and size. The file itself is not kept.
class SentFileChip extends StatelessWidget {
  final UploadInfo info;
  const SentFileChip({super.key, required this.info});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final icon = info.mime == UploadKind.pdf.mime
        ? Symbols.picture_as_pdf
        : info.mime.startsWith('image/')
        ? Symbols.image
        : Symbols.description;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 240),
      child: DecoratedBox(
        decoration: context.isSpooky
            ? ShapeDecoration(
                color: c.surfaceSunken,
                shape: JaggedBorder(
                  side: BorderSide(color: c.brand.withValues(alpha: 0.6)),
                  chamfer: 6,
                  toothDepth: 4,
                  toothWidth: 12,
                ),
              )
            : BoxDecoration(
                color: c.surfaceSunken,
                borderRadius: BorderRadius.circular(DwinoRadius.sm),
                border: Border.all(color: c.hairline),
              ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: DwinoSpacing.sm, vertical: DwinoSpacing.xs),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: c.textSecondary),
              const SizedBox(width: DwinoSpacing.sm),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(info.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.labelMedium),
                    Text(formatBytes(info.sizeBytes), style: text.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
