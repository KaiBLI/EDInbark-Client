import Foundation
import Observation

@MainActor
@Observable
final class AppSettings {
    private static let serverKey = "serverURL"

    /// The EDInbark server, e.g. "http://10.3.70.181:3001"
    var serverURL: String {
        didSet { UserDefaults.standard.set(serverURL, forKey: Self.serverKey) }
    }

    var api: APIClient? { APIClient(base: serverURL) }

    init() {
        serverURL = UserDefaults.standard.string(forKey: Self.serverKey) ?? ""
    }
}
