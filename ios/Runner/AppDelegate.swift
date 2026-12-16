import Flutter
import FoundationModels
import GoogleMaps
import ImageIO
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Maps-SDK-Key aus Info.plist (GMSApiKey = $(GOOGLE_MAPS_IOS_KEY), siehe docs/RELEASE.md).
    if let key = Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String, !key.isEmpty, !key.hasPrefix("$(") {
      GMSServices.provideAPIKey(key)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "FangfuchsFishIdentifier") {
      FishIdentifierChannel.register(messenger: registrar.messenger())
    }
  }
}

// MARK: - Fischerkennung per Foto (Apple Foundation Models, ab iOS 27, nur auf dem Gerät)

/// Kanal "de.fangfuchs/fish_id" für lib/services/fish_recognition.dart.
///  - availability → String (available, deviceNotEligible, appleIntelligenceNotEnabled, modelNotReady, unsupported)
///  - identify {path, species: [{id, name, latin}]} → {containsFish: Bool, candidates: [{id, confidence, reason}]}
enum FishIdentifierChannel {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "de.fangfuchs/fish_id", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "availability":
        result(availability())
      case "identify":
        guard let args = call.arguments as? [String: Any],
              let path = args["path"] as? String,
              let species = args["species"] as? [[String: String]] else {
          result(FlutterError(code: "bad_args", message: "path und species fehlen", details: nil))
          return
        }
        guard #available(iOS 27.0, *) else {
          result(FlutterError(code: "unsupported", message: "Braucht iOS 27", details: nil))
          return
        }
        Task {
          let answer: Any
          do {
            answer = try await FishIdentifier.identify(path: path, species: species)
          } catch let error as FishIdentifierError {
            answer = FlutterError(code: error.code, message: error.localizedDescription, details: nil)
          } catch let error as LanguageModelSession.GenerationError {
            if case .guardrailViolation = error {
              answer = FlutterError(code: "guardrail", message: error.localizedDescription, details: nil)
            } else {
              answer = FlutterError(code: "failed", message: error.localizedDescription, details: nil)
            }
          } catch {
            answer = FlutterError(code: "failed", message: error.localizedDescription, details: nil)
          }
          await MainActor.run { result(answer) }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  static func availability() -> String {
    guard #available(iOS 27.0, *) else { return "unsupported" }
    switch SystemLanguageModel.default.availability {
    case .available:
      return "available"
    case .unavailable(.deviceNotEligible):
      return "deviceNotEligible"
    case .unavailable(.appleIntelligenceNotEnabled):
      return "appleIntelligenceNotEnabled"
    case .unavailable(.modelNotReady):
      return "modelNotReady"
    default:
      return "unsupported"
    }
  }
}

struct FishIdentifierError: LocalizedError {
  let code: String
  let errorDescription: String?
}

@available(iOS 27.0, *)
@Generable
struct FishGuess {
  @Guide(description: "Die id der Fischart aus der Liste, exakt wie dort geschrieben")
  var id: String
  @Guide(description: "Wie sicher du dir bist, von 0 bis 100", .range(0...100))
  var confidence: Int
  @Guide(description: "Ein kurzer Satz auf Deutsch: welche sichtbaren Merkmale für diese Art sprechen")
  var reason: String
}

@available(iOS 27.0, *)
@Generable
struct FishIdentification {
  @Guide(description: "true, wenn auf dem Foto ein Fisch, Neunauge oder Krebs zu sehen ist")
  var containsFish: Bool
  @Guide(description: "Die bis zu drei wahrscheinlichsten Arten, die wahrscheinlichste zuerst", .maximumCount(3))
  var candidates: [FishGuess]
}

@available(iOS 27.0, *)
enum FishIdentifier {
  static func identify(path: String, species: [[String: String]]) async throws -> [String: Any] {
    let image = try loadImage(path: path)
    let list = species
      .compactMap { s -> String? in
        guard let id = s["id"], let name = s["name"] else { return nil }
        return "\(id) = \(name) (\(s["latin"] ?? ""))"
      }
      .joined(separator: "\n")

    let session = LanguageModelSession(
      instructions: """
        Du bist ein erfahrener Fischkundler für Deutschland und bestimmst Fische auf Fotos von Anglern. \
        Achte auf Körperform, Maul, Barteln, Flossen (Fettflosse, Farbe, Stellung), Schuppen, Zeichnung und Punkte. \
        Antworte nur mit Arten aus der Liste, die du bekommst. Wenn du unsicher bist, gib eine niedrige Sicherheit an.
        """
    )
    let response = try await session.respond(
      generating: FishIdentification.self,
      options: GenerationOptions(samplingMode: .greedy)
    ) {
      "Welche Art ist auf diesem Foto? Erlaubte Arten (id = Name (lateinisch)):\n\(list)"
      Attachment(image)
    }
    let r = response.content
    return [
      "containsFish": r.containsFish,
      "candidates": r.candidates.map { ["id": $0.id, "confidence": $0.confidence, "reason": $0.reason] },
    ]
  }

  /// Lädt das Foto richtig gedreht und verkleinert; das Modell braucht keine 12 Megapixel.
  private static func loadImage(path: String) throws -> CGImage {
    let url = URL(fileURLWithPath: path)
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: 1536,
    ]
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
      throw FishIdentifierError(code: "image", errorDescription: "Foto nicht lesbar")
    }
    return image
  }
}
