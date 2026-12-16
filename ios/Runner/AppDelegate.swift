import CloudKit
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
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "FangfuchsICloudSync") {
      ICloudSyncChannel.register(messenger: registrar.messenger())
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

// MARK: - Abgleich über die eigene iCloud (CloudKit, private Datenbank des Nutzers)

/// Kanal "de.fangfuchs/icloud_sync" für lib/services/sync/icloud_backend.dart.
/// Container iCloud.de.fangfuchs, eigene Zone "Fangfuchs", Record-Typen:
///  - SyncSnapshot (genau ein Record "snapshot"): payload (Asset, JSON), schemaVersion (Int64)
///  - SyncPhoto (Record "photo_<name>"): name (String), file (Asset)
enum ICloudSyncChannel {
  static let store = ICloudSyncStore()

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "de.fangfuchs/icloud_sync", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any] ?? [:]
      let request = ICloudSyncRequest(
        method: call.method,
        payload: args["payload"] as? String,
        names: args["names"] as? [String] ?? [],
        name: args["name"] as? String,
        path: args["path"] as? String
      )
      Task {
        let answer: Any?
        do {
          answer = try await store.handle(request)
        } catch let error as ICloudSyncError where error.code == "notImplemented" {
          answer = FlutterMethodNotImplemented
        } catch {
          answer = ICloudSyncStore.flutterError(error)
        }
        await MainActor.run { result(answer) }
      }
    }
  }
}

struct ICloudSyncRequest: Sendable {
  let method: String
  let payload: String?
  let names: [String]
  let name: String?
  let path: String?
}

struct ICloudSyncError: LocalizedError {
  let code: String
  let errorDescription: String?
}

actor ICloudSyncStore {
  private let container = CKContainer(identifier: "iCloud.de.fangfuchs")
  private var db: CKDatabase { container.privateCloudDatabase }
  private let zoneID = CKRecordZone.ID(zoneName: "Fangfuchs", ownerName: CKCurrentUserDefaultName)
  private var snapshotID: CKRecord.ID { CKRecord.ID(recordName: "snapshot", zoneID: zoneID) }
  private var zoneReady = false
  /// Zuletzt gelesener Stand samt Änderungsmarke, damit Speichern Konflikte erkennt.
  private var lastSnapshot: CKRecord?

  func handle(_ r: ICloudSyncRequest) async throws -> Any? {
    switch r.method {
    case "status":
      switch try await container.accountStatus() {
      case .available: return "available"
      case .noAccount: return "noAccount"
      case .restricted: return "restricted"
      case .temporarilyUnavailable: return "temporarilyUnavailable"
      default: return "couldNotDetermine"
      }
    case "fetchSnapshot":
      return try await fetchSnapshot(retry: true)
    case "saveSnapshot":
      guard let payload = r.payload else { throw ICloudSyncError(code: "bad_args", errorDescription: "payload fehlt") }
      return try await saveSnapshot(payload)
    case "existingPhotos":
      return try await existingPhotos(r.names)
    case "uploadPhoto":
      guard let name = r.name, let path = r.path else { throw ICloudSyncError(code: "bad_args", errorDescription: "name/path fehlt") }
      try await ensureZone()
      let record = CKRecord(recordType: "SyncPhoto", recordID: photoID(name))
      record["name"] = name as NSString
      record["file"] = CKAsset(fileURL: URL(fileURLWithPath: path))
      let (saved, _) = try await db.modifyRecords(saving: [record], deleting: [], savePolicy: .allKeys, atomically: false)
      if case .failure(let error) = saved[record.recordID] { throw error }
      return nil
    case "downloadPhoto":
      guard let name = r.name, let path = r.path else { throw ICloudSyncError(code: "bad_args", errorDescription: "name/path fehlt") }
      do {
        let record = try await db.record(for: photoID(name))
        guard let asset = record["file"] as? CKAsset, let source = asset.fileURL else { return false }
        let target = URL(fileURLWithPath: path)
        try? FileManager.default.removeItem(at: target)
        try FileManager.default.copyItem(at: source, to: target)
        return true
      } catch let error as CKError where error.code == .unknownItem || error.code == .zoneNotFound {
        return false
      }
    case "deleteAll":
      do {
        _ = try await db.modifyRecordZones(saving: [], deleting: [zoneID])
      } catch let error as CKError where error.code == .zoneNotFound || error.code == .userDeletedZone {
        // schon gelöscht
      }
      zoneReady = false
      lastSnapshot = nil
      return nil
    default:
      throw ICloudSyncError(code: "notImplemented", errorDescription: r.method)
    }
  }

  private func photoID(_ name: String) -> CKRecord.ID {
    CKRecord.ID(recordName: "photo_\(name)", zoneID: zoneID)
  }

  private func ensureZone() async throws {
    if zoneReady { return }
    _ = try await db.modifyRecordZones(saving: [CKRecordZone(zoneID: zoneID)], deleting: [])
    zoneReady = true
  }

  private func fetchSnapshot(retry: Bool) async throws -> String? {
    try await ensureZone()
    do {
      let record = try await db.record(for: snapshotID)
      lastSnapshot = record
      guard let asset = record["payload"] as? CKAsset, let url = asset.fileURL else { return nil }
      return try String(contentsOf: url, encoding: .utf8)
    } catch let error as CKError where error.code == .unknownItem {
      lastSnapshot = nil
      return nil
    } catch let error as CKError where retry && (error.code == .zoneNotFound || error.code == .userDeletedZone) {
      // Zone wurde auf einem anderen Gerät gelöscht: neu anlegen.
      zoneReady = false
      lastSnapshot = nil
      return try await fetchSnapshot(retry: false)
    }
  }

  private func saveSnapshot(_ payload: String) async throws -> String {
    try await ensureZone()
    let record = lastSnapshot ?? CKRecord(recordType: "SyncSnapshot", recordID: snapshotID)
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("fangfuchs-snapshot-\(UUID().uuidString).json")
    try payload.write(to: url, atomically: true, encoding: .utf8)
    defer { try? FileManager.default.removeItem(at: url) }
    record["payload"] = CKAsset(fileURL: url)
    record["schemaVersion"] = 1 as NSNumber
    // Nur speichern, wenn seit dem Lesen kein anderes Gerät gespeichert hat.
    let (saved, _) = try await db.modifyRecords(
      saving: [record], deleting: [], savePolicy: .ifServerRecordUnchanged, atomically: false)
    switch saved[record.recordID] {
    case .success(let stored):
      lastSnapshot = stored
      return "ok"
    case .failure(let error as CKError) where error.code == .serverRecordChanged:
      lastSnapshot = error.serverRecord
      return "conflict"
    case .failure(let error):
      throw error
    case nil:
      throw ICloudSyncError(code: "failed", errorDescription: "Keine Antwort von iCloud")
    }
  }

  private func existingPhotos(_ names: [String]) async throws -> [String] {
    try await ensureZone()
    var found: [String] = []
    var start = 0
    while start < names.count {
      let chunk = Array(names[start..<min(start + 200, names.count)])
      start += 200
      let results = try await db.records(for: chunk.map(photoID), desiredKeys: ["name"])
      for (id, result) in results {
        if case .success = result { found.append(String(id.recordName.dropFirst("photo_".count))) }
      }
    }
    return found
  }

  static func flutterError(_ error: Error) -> FlutterError {
    if let ck = error as? CKError {
      let code: String
      switch ck.code {
      case .quotaExceeded: code = "quotaExceeded"
      case .notAuthenticated: code = "notAuthenticated"
      case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited, .zoneBusy: code = "network"
      default: code = "ck_\(ck.code.rawValue)"
      }
      return FlutterError(code: code, message: ck.localizedDescription, details: nil)
    }
    if let e = error as? ICloudSyncError {
      return FlutterError(code: e.code, message: e.errorDescription, details: nil)
    }
    return FlutterError(code: "failed", message: error.localizedDescription, details: nil)
  }
}
