// The content policy the playback engine uses for Tutor SVG and LaTeX (Requirement 27.10, 27.11).
import 'package:dwino_ai/features/tutor/ai/latex_policy.dart';
import 'package:dwino_ai/features/tutor/ai/svg_sanitizer.dart';
import 'package:dwino_ai/features/tutor/playback/action_translator.dart';

/// Sanitised SVG and allow-listed LaTeX.
ContentPolicy tutorContentPolicy() => ContentPolicy(sanitizeSvg: sanitizeSvg, allowLatex: allowLatex);
