import 'dart:convert';

import 'package:flutter_svg/svg.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:octo_image/octo_image.dart' show OctoImage;
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';

class DwinoNetworkImage extends StatelessWidget {
  final Widget? loadingWidget;
  final Widget? errorWidget;
  final double? height;
  final double? width;
  final int? cacheHeight;
  final int? cacheWidth;
  final BoxFit? fit;
  final String imageUrl;
  final Alignment alignment;
  final bool showLabelWhenLoading;

  const DwinoNetworkImage({
    super.key,
    required this.imageUrl,
    this.loadingWidget,
    this.errorWidget,
    this.fit,
    this.height,
    this.width,
    this.cacheHeight,
    this.cacheWidth,
    this.alignment = Alignment.center,
    this.showLabelWhenLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrl.endsWith(".svg")) {
      return SvgPicture.network(
        imageUrl,
        height: height,
        width: width,
        fit: fit ?? .contain,
        alignment: alignment,
        errorBuilder: buildError,
        placeholderBuilder: buildPlaceholder,
      );
    }

    return OctoImage(
      image: imageUrl.startsWith("data:image")
          ? MemoryImage(base64Decode(imageUrl.split(';base64,').last))
          : NetworkImage(imageUrl),
      filterQuality: FilterQuality.medium,
      height: height,
      width: width,
      memCacheHeight: cacheHeight,
      memCacheWidth: cacheWidth,
      fit: fit,
      alignment: alignment,
      placeholderBuilder: buildPlaceholder,
      fadeInDuration: const Duration(milliseconds: 300),
      fadeOutDuration: const Duration(milliseconds: 600),
      errorBuilder: buildError,
    );
  }

  Widget buildError(BuildContext context, Object error, StackTrace? stack) {
    final widget =
        errorWidget ??
        Center(child: Icon(Symbols.error, color: context.colors.dangerText));
    return widget;
  }

  Widget buildPlaceholder(BuildContext context) =>
      loadingWidget ??
      Center(
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(
            mainAxisSize: .min,
            spacing: 8,
            children: [
              CircularProgressIndicator.adaptive(),
              if (showLabelWhenLoading)
                Text(
                  context.tr.core.widgets.networkImageLoading,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
            ],
          ),
        ),
      );
}
