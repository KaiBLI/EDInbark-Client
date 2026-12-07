import Foundation

// Types of the EDInbark server API - see api/openapi.yaml.
// Decoded with `.convertFromSnakeCase`, unknown fields are ignored.

struct AudioFormat: Decodable, Hashable {
    let codec: String
    let bitrate: Int
}

struct ServiceComponent: Decodable, Hashable {
    let subchannelId: Int?
    /// "aac" / "mp2", nil for non-audio components
    let audioCodec: String?
    let audioFormat: AudioFormat?
}

struct Service: Decodable, Hashable {
    let sid: Int
    let label: String?
    let components: [ServiceComponent]
}

struct DirectoryEnsemble: Decodable, Hashable, Identifiable {
    let host: String
    let port: Int
    let label: String?
    let services: [Service]

    var id: String { "\(host):\(port)" }
}

struct SourceStatus: Decodable, Equatable {
    /// connecting / connected / disconnected
    let state: String
    let reason: String?
}

struct DlPlusTag: Decodable, Equatable {
    let kind: String
    let value: String
}

struct DynamicLabel: Decodable, Equatable {
    let scid: Int
    let label: String
    let dlPlus: [DlPlusTag]?
}

struct Slide: Decodable, Equatable {
    let scid: Int
    let mimetype: String
    let md5: String
}

enum ServerEvent {
    case status(SourceStatus)
    case dynamicLabel(DynamicLabel)
    case slide(Slide)
}

/// A playable audio service
struct Station: Hashable, Identifiable {
    let host: String
    let port: Int
    let sid: Int
    let label: String
    let ensembleLabel: String
    /// e.g. "HE-AAC-v2 · 72 kbit/s"
    let format: String

    var id: String { "\(host):\(port)/\(sid)" }
}

extension DirectoryEnsemble {
    var displayLabel: String {
        let trimmed = label?.trimmingCharacters(in: .whitespaces) ?? ""
        return trimmed.isEmpty ? "Ensemble \(host):\(port)" : trimmed
    }

    /// Audio services, sorted by label
    var stations: [Station] {
        services.compactMap { service -> Station? in
            guard let audio = service.components.first(where: { $0.audioCodec != nil }) else {
                return nil
            }
            let trimmed = service.label?.trimmingCharacters(in: .whitespaces) ?? ""
            let label = trimmed.isEmpty ? String(format: "Service 0x%04X", service.sid) : trimmed
            let format = audio.audioFormat.map { "\($0.codec) · \($0.bitrate) kbit/s" } ?? ""
            return Station(
                host: host, port: port, sid: service.sid,
                label: label, ensembleLabel: displayLabel, format: format)
        }
        .sorted { $0.label.localizedCaseInsensitiveCompare($1.label) == .orderedAscending }
    }
}
