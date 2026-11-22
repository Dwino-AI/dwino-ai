// Transient things drawn over the board during a Tutor reply: elements fading in and the pointer.
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:flutter/foundation.dart';

/// Where the Tutor points, with an optional label.
@immutable
class TutorPointer {
  final Pt at;
  final String? label;
  const TutorPointer(this.at, this.label);
}

/// State only: the board view paints it. Nothing here is stored or sent.
class BoardOverlays {
  /// Opacity (0 to 1) of the elements that are animating in, by element id. Elements not listed are fully visible.
  final ValueNotifier<Map<String, double>> reveal = ValueNotifier(const {});
  final ValueNotifier<TutorPointer?> pointer = ValueNotifier(null);

  void dispose() {
    reveal.dispose();
    pointer.dispose();
  }
}
