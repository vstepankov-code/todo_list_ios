import Foundation

enum DeviceRole: String {
    case adult
    case child
}

struct GuestSessionResult {
    let token: String
    let role: DeviceRole?
}

enum GuestSession {
    private static let tokenKey = "collie.access_token"

    static func restore(baseURL: URL, locale: String) async -> GuestSessionResult? {
        let deviceId = DeviceIdentity.id()
        if let token = UserDefaults.standard.string(forKey: tokenKey) {
            switch await request(baseURL: baseURL, path: "api/v1/auth/me", method: "GET", body: nil, token: token, deviceId: deviceId, locale: locale) {
            case .ok(let me):
                return remember(me)
            case .unauthorized:
                UserDefaults.standard.removeObject(forKey: tokenKey)
            case .failed:
                break
            }
        }
        let payload = await request(
            baseURL: baseURL,
            path: "api/v1/auth/guest",
            method: "POST",
            body: ["device_id": deviceId, "preferred_language": locale],
            token: nil,
            deviceId: deviceId,
            locale: locale
        )
        switch payload {
        case .ok(let body):
            return remember(body)
        default:
            return nil
        }
    }

    static func chooseRole(_ role: DeviceRole, baseURL: URL, locale: String) async -> GuestSessionResult? {
        guard let restored = await restore(baseURL: baseURL, locale: locale) else { return nil }
        let payload = await request(
            baseURL: baseURL,
            path: "api/v1/auth/role",
            method: "POST",
            body: ["is_child": role == .child],
            token: restored.token,
            deviceId: DeviceIdentity.id(),
            locale: locale
        )
        switch payload {
        case .ok(let body):
            return remember(body)
        default:
            return nil
        }
    }

    private static func remember(_ payload: SessionPayload) -> GuestSessionResult? {
        guard let token = payload.access_token else { return nil }
        UserDefaults.standard.set(token, forKey: tokenKey)
        let role: DeviceRole? = switch payload.is_child {
        case true: .child
        case false: .adult
        default: nil
        }
        return GuestSessionResult(token: token, role: role)
    }

    private static func request(
        baseURL: URL,
        path: String,
        method: String,
        body: [String: Any]?,
        token: String?,
        deviceId: String,
        locale: String
    ) async -> Call {
        let root = baseURL.absoluteString.hasSuffix("/") ? baseURL : baseURL.appendingPathComponent("")
        guard let url = URL(string: path, relativeTo: root) else { return .failed }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(locale, forHTTPHeaderField: "X-App-Locale")
        request.setValue(deviceId, forHTTPHeaderField: "X-Device-Id")
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse
        else { return .failed }
        if http.statusCode == 401 { return .unauthorized }
        guard (200..<300).contains(http.statusCode),
              let payload = try? JSONDecoder().decode(SessionPayload.self, from: data)
        else { return .failed }
        return .ok(payload)
    }
}

private enum Call {
    case ok(SessionPayload)
    case unauthorized
    case failed
}

private struct SessionPayload: Decodable {
    let access_token: String?
    let is_child: Bool?
}
