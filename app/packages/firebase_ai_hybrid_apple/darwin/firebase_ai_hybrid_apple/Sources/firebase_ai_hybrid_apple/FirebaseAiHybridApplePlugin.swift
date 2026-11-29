// The iOS and macOS side of the Hybrid_Bridge (design "Hybrid bridge", A5). It only exposes the Firebase AI Logic
// hybrid calls and passes the SDK values back as plain maps. The mode, the cloud model, the prompt and every
// decision come from Dart; the protocol is the one of `channel_hybrid_bridge.dart`, shared with Android. No prompt
// or answer is logged.
import FirebaseAILogic
import Foundation

#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

public final class FirebaseAiHybridApplePlugin: NSObject, FlutterPlugin {
  private static let methodChannel = "dev.berete.dwinoai/hybrid"
  private static let downloadChannel = "dev.berete.dwinoai/hybrid/download"
  private static let streamChannel = "dev.berete.dwinoai/hybrid/stream"

  /// Calls in flight by request id. Touched on the main thread only.
  private var tasks: [String: Task<Void, Never>] = [:]

  public static func register(with registrar: FlutterPluginRegistrar) {
    #if os(iOS)
      let messenger = registrar.messenger()
    #else
      let messenger = registrar.messenger
    #endif
    let instance = FirebaseAiHybridApplePlugin()
    registrar.addMethodCallDelegate(
      instance, channel: FlutterMethodChannel(name: methodChannel, binaryMessenger: messenger))
    // The OS downloads the on-device model when Apple Intelligence is on; the app cannot start a download.
    FlutterEventChannel(name: downloadChannel, binaryMessenger: messenger)
      .setStreamHandler(EndedStream())
    FlutterEventChannel(name: streamChannel, binaryMessenger: messenger)
      .setStreamHandler(GenerationStream(owner: instance))
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "checkStatus":
      result(["status": Self.availabilityName()])
    case "warmUp":
      result([String: Any]())
    case "generate":
      let args = call.arguments as? [String: Any] ?? [:]
      let id = args["id"] as? String ?? ""
      tasks[id] = Task { [weak self] in
        let answer: [String: Any?]
        do {
          let response = try await Self.session(args).respond(
            to: Self.parts(args), options: Self.options(args))
          answer = Self.responseMap(response.rawResponse, text: response.content)
        } catch is CancellationError {
          return  // Dart already stopped waiting
        } catch {
          answer = ["error": "model_error", "retryable": true]
        }
        await MainActor.run {
          self?.tasks[id] = nil
          result(answer)
        }
      }
    case "cancel":
      if let id = (call.arguments as? [String: Any])?["id"] as? String {
        tasks.removeValue(forKey: id)?.cancel()
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // ---- SDK objects ----

  /// The SDK availability of the system model, by name.
  static func availabilityName() -> String {
    switch FirebaseAI.SystemLanguageModel.systemModel().availability {
    case .available:
      return "available"
    case let .unavailable(reason):
      switch reason {
      case .deviceNotEligible: return "deviceNotEligible"
      case .appleIntelligenceNotEnabled: return "appleIntelligenceNotEnabled"
      case .modelNotReady: return "modelNotReady"
      default: return "unknown"
      }
    }
  }

  /// A session for one request, with the mode and the cloud model Dart chose. A new session per call: a session
  /// keeps history, and every call is self-contained.
  static func session(_ args: [String: Any]) -> GenerativeModelSession {
    // The backend Dart chose: Agent Platform (with its location) or the Gemini Developer API.
    let backend: Backend =
      args["backend"] as? String == "agent_platform"
      ? .agentPlatform(location: args["location"] as? String ?? "global") : .googleAI()
    let ai = FirebaseAI.firebaseAI(backend: backend, useLimitedUseAppCheckTokens: true)
    let cloud = args["cloudModel"] as? String ?? ""
    let model: any LanguageModelProvider
    switch args["mode"] as? String {
    case "prefer_on_device":
      model = .hybridModel(primary: .systemModel(), secondary: .geminiModel(name: cloud))
    case "only_in_cloud":
      model = .geminiModel(name: cloud)
    default:
      model = .systemModel()
    }
    return ai.generativeModelSession(model: model)
  }

  static func parts(_ args: [String: Any]) -> [PartsRepresentable] {
    var parts: [PartsRepresentable] = [args["prompt"] as? String ?? ""]
    if let bytes = args["imageBytes"] as? FlutterStandardTypedData, let mime = args["imageMime"] as? String {
      parts.append(InlineDataPart(data: bytes.data, mimeType: mime))
    }
    return parts
  }

  static func options(_ args: [String: Any]) -> GenerationConfig {
    GenerationConfig(maxOutputTokens: args["maxOutputTokens"] as? Int)
  }

  // ---- results as plain maps ----

  /// `modelVersion` names the model that answered; Dart reads the on-device name from it.
  static func responseMap(_ r: GenerateContentResponse, text: String) -> [String: Any?] {
    ["text": text, "modelVersion": r.modelVersion, "usage": r.usageMetadata.map(usageMap)]
  }

  static func usageMap(_ u: GenerateContentResponse.UsageMetadata) -> [String: Any] {
    [
      "promptTokenCount": u.promptTokenCount,
      "candidatesTokenCount": u.candidatesTokenCount,
      "thoughtsTokenCount": u.thoughtsTokenCount,
      "cachedContentTokenCount": u.cachedContentTokenCount,
      "toolUsePromptTokenCount": u.toolUsePromptTokenCount,
      "promptTokensDetails": u.promptTokensDetails.map(detailMap),
      "candidatesTokensDetails": u.candidatesTokensDetails.map(detailMap),
      "cacheTokensDetails": u.cacheTokensDetails.map(detailMap),
    ]
  }

  static func detailMap(_ d: ModalityTokenCount) -> [String: Any] {
    ["modality": d.modality.rawValue, "tokenCount": d.tokenCount]
  }

  // ---- streams ----

  /// The download channel: nothing to download from the app, so it ends at once.
  private final class EndedStream: NSObject, FlutterStreamHandler {
    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
      -> FlutterError?
    {
      events(FlutterEndOfEventStream)
      return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? { nil }
  }

  /// A streamed answer: `{snapshot}` with the text so far, then `{done, modelVersion, usage}`.
  private final class GenerationStream: NSObject, FlutterStreamHandler {
    weak var owner: FirebaseAiHybridApplePlugin?
    private var task: Task<Void, Never>?

    init(owner: FirebaseAiHybridApplePlugin) {
      self.owner = owner
    }

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
      -> FlutterError?
    {
      let args = arguments as? [String: Any] ?? [:]
      let id = args["id"] as? String ?? ""
      task?.cancel()
      let task = Task {
        var last: GenerateContentResponse?
        do {
          let stream = FirebaseAiHybridApplePlugin.session(args).streamResponse(
            to: FirebaseAiHybridApplePlugin.parts(args), options: FirebaseAiHybridApplePlugin.options(args))
          for try await snapshot in stream {
            last = snapshot.rawResponse
            let text = snapshot.content
            await MainActor.run { events(["snapshot": text]) }
          }
          let final = last
          await MainActor.run {
            events([
              "done": true,
              "modelVersion": final?.modelVersion as Any,
              "usage": final?.usageMetadata.map(FirebaseAiHybridApplePlugin.usageMap) as Any,
            ])
            events(FlutterEndOfEventStream)
          }
        } catch is CancellationError {
          // Dart stopped listening.
        } catch {
          await MainActor.run {
            events(["error": "model_error", "retryable": true])
            events(FlutterEndOfEventStream)
          }
        }
      }
      self.task = task
      owner?.tasks[id] = task
      return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
      task?.cancel()
      task = nil
      return nil
    }
  }
}
