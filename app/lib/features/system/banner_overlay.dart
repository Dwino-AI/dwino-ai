// Hosts a top banner that sits above the Navigator. It needs its own Material (ink for the buttons) and its own
// Overlay (tooltips of the dismiss button). The single non-positioned entry sizes the Overlay to the banner.
import 'package:flutter/material.dart';

class BannerOverlay extends StatefulWidget {
  final Widget child;
  const BannerOverlay({super.key, required this.child});

  @override
  State<BannerOverlay> createState() => _BannerOverlayState();
}

class _BannerOverlayState extends State<BannerOverlay> {
  late final OverlayEntry _entry = OverlayEntry(
    canSizeOverlay: true,
    builder: (context) => Material(type: MaterialType.transparency, child: widget.child),
  );

  @override
  void didUpdateWidget(BannerOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    _entry.markNeedsBuild();
  }

  @override
  void dispose() {
    _entry
      ..remove()
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Overlay(initialEntries: [_entry]);
}
