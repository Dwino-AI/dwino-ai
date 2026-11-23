# Used only when Swift Package Manager is off. The app builds with Swift Package Manager (Package.swift).
Pod::Spec.new do |s|
  s.name             = 'firebase_ai_hybrid_apple'
  s.version          = '0.0.1'
  s.summary          = 'Apple side of the Dwino AI Hybrid_Bridge.'
  s.homepage         = 'https://dwinoai.com'
  s.license          = { :type => 'Proprietary' }
  s.author           = 'Dwino AI'
  s.source           = { :path => '.' }
  s.source_files     = 'firebase_ai_hybrid_apple/Sources/firebase_ai_hybrid_apple/**/*.swift'
  s.ios.dependency 'Flutter'
  s.osx.dependency 'FlutterMacOS'
  s.dependency 'FirebaseAILogic', '12.19.3'
  s.ios.deployment_target = '16.0'
  s.osx.deployment_target = '14.0'
  s.swift_version = '5.9'
end
