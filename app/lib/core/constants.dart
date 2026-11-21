
import 'package:flutter/foundation.dart';

final kIsApple = {TargetPlatform.iOS, TargetPlatform.macOS}.contains(defaultTargetPlatform);

final dwinoTermsOfServiceUrl = "https://dwinoai.com/legal/terms-of-service";
final dwinoPrivacyPolicyUrl = "https://dwinoai.com/legal/privacy-policy";

/// 1 credit = 1 000 000 micro-credits.
const kMicroCreditsPerCredit = 1000000;

/// Firestore document size limit the Platform assumes, and the per-binary-field ceiling inside it.
const kMaxDocumentBytes = 1024 * 1024;
const kMaxBinaryFieldBytes = 900 * 1024;

/// Local Firestore cache budget (the SDK maximum).
const kFirestoreCacheBytes = 100 * 1024 * 1024;