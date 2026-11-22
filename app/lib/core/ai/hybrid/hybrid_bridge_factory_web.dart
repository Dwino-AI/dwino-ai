import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/hybrid/web_hybrid_bridge.dart';
import 'package:firebase_core/firebase_core.dart';

HybridBridge createPlatformHybridBridge() => WebHybridBridge(
  firebaseOptions: () {
    final o = Firebase.app().options;
    return {
      'apiKey': o.apiKey,
      'appId': o.appId,
      'projectId': o.projectId,
      'messagingSenderId': o.messagingSenderId,
      if (o.authDomain != null) 'authDomain': o.authDomain,
      if (o.storageBucket != null) 'storageBucket': o.storageBucket,
    };
  },
);
