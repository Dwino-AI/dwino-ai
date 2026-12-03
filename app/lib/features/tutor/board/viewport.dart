// The board camera: zoom and the board point at the centre of the view (Requirement 21, 24).
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Matrix4;

/// Maps between widget pixels and board units for one widget size and one camera state. The board is letterboxed
/// at zoom 1, so an axis that fits entirely stays centred.
@immutable
final class BoardTransform {
  final Size size;
  final double zoom;
  final Pt center;

  /// Board units to pixels.
  final double scale;

  const BoardTransform._(this.size, this.zoom, this.center, this.scale);

  factory BoardTransform(Size size, double zoom, Pt center) {
    final safeZoom = zoom.clamp(ViewportController.minZoom, ViewportController.maxZoom).toDouble();
    final fit = fitScale(size);
    final scale = fit * safeZoom;
    if (scale <= 0 || size.isEmpty) return BoardTransform._(size, safeZoom, center, scale);
    double axis(double c, double extentPx, double board) {
      final half = extentPx / (2 * scale);
      if (half * 2 >= board) return board / 2;
      return c.clamp(half, board - half).toDouble();
    }

    final clamped = Pt(axis(center.x, size.width, BoardSpec.width), axis(center.y, size.height, BoardSpec.height));
    return BoardTransform._(size, safeZoom, clamped, scale);
  }

  static double fitScale(Size size) => size.isEmpty ? 0 : math.min(size.width / BoardSpec.width, size.height / BoardSpec.height);

  Pt toBoard(Offset local) => Pt(
    (local.dx - size.width / 2) / scale + center.x,
    (local.dy - size.height / 2) / scale + center.y,
  );

  Offset toScreen(Pt p) => Offset((p.x - center.x) * scale + size.width / 2, (p.y - center.y) * scale + size.height / 2);

  Matrix4 get matrix => Matrix4.identity()
    ..translateByDouble(size.width / 2 - center.x * scale, size.height / 2 - center.y * scale, 0, 1)
    ..scaleByDouble(scale, scale, 1, 1);
}

/// Zoom and centre of the camera. Changes made by the user, and the start of a touch on the board, are announced on
/// [userAdjustments], so the camera director stops the movement it is running (Requirement 24.9). While the user
/// holds the board ([userHolding]), the director does not frame anything.
class ViewportController extends ChangeNotifier {
  static const double minZoom = 1;
  static const double maxZoom = 8;

  double _zoom = 1;
  Pt _center = const Pt(BoardSpec.width / 2, BoardSpec.height / 2);
  final StreamController<void> _user = StreamController<void>.broadcast(sync: true);

  /// Size of the widget that shows the board, set by the board view. The camera director needs it to frame a rect.
  Size viewSize = Size.zero;

  double get zoom => _zoom;
  Pt get center => _center;
  Stream<void> get userAdjustments => _user.stream;

  int _holds = 0;

  /// True while a gesture of the user is in progress on the board (a pointer down, a trackpad gesture, a wheel
  /// burst). The board view balances every [holdByUser] with a [releaseByUser].
  bool get userHolding => _holds > 0;

  /// A gesture starts. Announced on [userAdjustments], so a running camera movement stops under the user's hand.
  void holdByUser() {
    _holds++;
    _user.add(null);
  }

  void releaseByUser() {
    if (_holds > 0) _holds--;
  }

  /// Sets the camera without announcing a user change (camera director, resume).
  void set({required double zoom, required Pt center}) {
    final z = zoom.clamp(minZoom, maxZoom).toDouble();
    final c = BoardGeometry.clampPoint(center);
    if (c == null || !zoom.isFinite) return;
    if (z == _zoom && c == _center) return;
    _zoom = z;
    _center = c;
    notifyListeners();
  }

  /// Pans by a pixel delta.
  void panBy(Offset deltaPx, Size size) {
    final t = BoardTransform(size, _zoom, _center);
    if (t.scale <= 0) return;
    set(zoom: _zoom, center: Pt(t.center.x - deltaPx.dx / t.scale, t.center.y - deltaPx.dy / t.scale));
    _user.add(null);
  }

  /// Multiplies the zoom by [factor], keeping the board point under [focal] fixed.
  void zoomBy(double factor, Offset focal, Size size) {
    if (!factor.isFinite || factor <= 0) return;
    final before = BoardTransform(size, _zoom, _center);
    if (before.scale <= 0) return;
    final anchor = before.toBoard(focal);
    final z = (_zoom * factor).clamp(minZoom, maxZoom).toDouble();
    final scale = BoardTransform.fitScale(size) * z;
    final c = Pt(
      anchor.x - (focal.dx - size.width / 2) / scale,
      anchor.y - (focal.dy - size.height / 2) / scale,
    );
    set(zoom: z, center: c);
    _user.add(null);
  }

  @override
  void dispose() {
    _user.close();
    super.dispose();
  }
}
