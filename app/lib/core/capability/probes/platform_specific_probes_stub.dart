import 'package:dwino_ai/core/capability/capability_types.dart';

/// Platforms with neither `dart:io` nor `dart:js_interop` (unit tests on a bare VM use the io variant).
Future<Map<Probe, ProbeResult>> platformSpecificProbes() async => const {};
