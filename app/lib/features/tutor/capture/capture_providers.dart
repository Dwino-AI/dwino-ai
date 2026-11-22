// Providers of the turn capture feature.
import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/features/tutor/capture/encoder/encoder_self_test.dart';
import 'package:dwino_ai/features/tutor/capture/encoder/turn_video_encoder.dart';
import 'package:dwino_ai/features/tutor/capture/encoder/turn_video_encoder_factory.dart' as platform;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../../generated/features/tutor/capture/capture_providers.g.dart';

/// Creates a fresh encoder for one turn. Tests replace it with a fake.
@Riverpod(keepAlive: true)
TurnVideoEncoder Function() turnVideoEncoderFactory(Ref ref) => platform.createPlatformEncoder;

@Riverpod(keepAlive: true)
List<SelfTestCase> captureSelfTests(Ref ref) => [EncoderSelfTest(ref.watch(turnVideoEncoderFactoryProvider))];
