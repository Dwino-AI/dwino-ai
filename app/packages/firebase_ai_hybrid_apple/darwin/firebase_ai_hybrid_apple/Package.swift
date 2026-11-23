// swift-tools-version: 5.9
import PackageDescription

// Must equal the firebase-ios-sdk version that firebase_core pins (firebase_core 4.15.2: 12.19.3), so the app
// resolves one copy of the SDK. Update both together.
let firebaseSdkVersion: Version = "12.19.3"

let package = Package(
  name: "firebase_ai_hybrid_apple",
  platforms: [
    .iOS("16.0"),
    .macOS("14.0"),
  ],
  products: [
    .library(name: "firebase-ai-hybrid-apple", targets: ["firebase_ai_hybrid_apple"])
  ],
  dependencies: [
    .package(url: "https://github.com/firebase/firebase-ios-sdk", exact: firebaseSdkVersion),
    .package(name: "FlutterFramework", path: "../FlutterFramework"),
  ],
  targets: [
    .target(
      name: "firebase_ai_hybrid_apple",
      dependencies: [
        .product(name: "FirebaseAILogic", package: "firebase-ios-sdk"),
        .product(name: "FlutterFramework", package: "FlutterFramework"),
      ]
    )
  ]
)
