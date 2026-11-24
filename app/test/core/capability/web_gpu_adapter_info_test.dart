import 'package:dwino_ai/core/capability/probes/web_gpu_adapter_info.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reference machine with empty device and description is hardware', () {
    expect(isHardwareWebGpuAdapter(vendor: 'apple', architecture: 'metal-3'), isTrue);
  });

  test('SwiftShader, llvmpipe and fallback flags are not hardware', () {
    expect(isHardwareWebGpuAdapter(vendor: 'google', architecture: 'swiftshader'), isFalse);
    expect(isHardwareWebGpuAdapter(vendor: 'mesa', description: 'llvmpipe (LLVM 15)'), isFalse);
    expect(isHardwareWebGpuAdapter(infoIsFallback: true), isFalse);
    expect(isHardwareWebGpuAdapter(adapterIsFallback: true), isFalse);
  });
}
