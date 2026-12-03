import Foundation

enum AppLocale {
    static let supported = ["ru", "en", "zh-Hans", "es"]

    static func fromDevice(_ language: String = Locale.current.language.languageCode?.identifier ?? "en") -> String {
        switch language.lowercased().split(separator: "-").first.map(String.init) ?? language {
        case "ru": return "ru"
        case "en": return "en"
        case "es": return "es"
        case "zh": return "zh-Hans"
        default: return "en"
        }
    }
}

struct Phrases {
    var locale: String
    var packs: [String: [String: String]]

    func t(_ key: String, _ params: [String: String] = [:]) -> String {
        let template = packs[locale]?[key] ?? packs["en"]?[key] ?? packs["ru"]?[key] ?? key
        return params.reduce(template) { text, pair in
            text.replacingOccurrences(of: "{\(pair.key)}", with: pair.value)
        }
    }
}

final class CatalogStore {
    private let defaults = UserDefaults.standard
    private let folder: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        folder = base.appendingPathComponent("Collie", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    func savedRole() -> DeviceRole? { DeviceRole.fromStored(defaults.string(forKey: "role")) }

    func saveRole(_ role: DeviceRole) { defaults.set(role.rawValue, forKey: "role") }

    func savedLocale() -> String? {
        guard let value = defaults.string(forKey: "locale"), AppLocale.supported.contains(value) else { return nil }
        return value
    }

    func saveLocale(_ locale: String) {
        guard AppLocale.supported.contains(locale) else { return }
        defaults.set(locale, forKey: "locale")
    }

    func savedZone() -> String? {
        let value = defaults.string(forKey: "zone")?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? nil : value
    }

    func saveZone(_ zoneId: String?) {
        if let zoneId, !zoneId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            defaults.set(zoneId, forKey: "zone")
        } else {
            defaults.removeObject(forKey: "zone")
        }
    }

    func etag(_ locale: String) -> String? { defaults.string(forKey: "etag_\(locale)") }

    func cached(_ locale: String) -> [String: String]? {
        let file = folder.appendingPathComponent("i18n-\(locale).json")
        guard let data = try? Data(contentsOf: file),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: String]
        else { return nil }
        return object
    }

    func saveCache(_ locale: String, strings: [String: String], etag: String?) {
        let file = folder.appendingPathComponent("i18n-\(locale).json")
        if let data = try? JSONSerialization.data(withJSONObject: strings) {
            try? data.write(to: file)
        }
        defaults.set(etag, forKey: "etag_\(locale)")
    }
}

enum CatalogFetch {
    case fresh([String: String], String?)
    case notModified
}

func fetchCatalog(baseURL: String, locale: String, etag: String?) async -> CatalogFetch? {
    var root = baseURL
    if !root.hasSuffix("/") { root += "/" }
    guard let url = URL(string: "\(root)api/v1/i18n/catalog?locale=\(locale)") else { return nil }
    var request = URLRequest(url: url)
    request.setValue("application/json", forHTTPHeaderField: "Accept")
    request.setValue(locale, forHTTPHeaderField: "X-App-Locale")
    if let etag, !etag.isEmpty { request.setValue(etag, forHTTPHeaderField: "If-None-Match") }
    guard let (data, response) = try? await URLSession.shared.data(for: request),
          let http = response as? HTTPURLResponse
    else { return nil }
    if http.statusCode == 304 { return .notModified }
    guard (200..<300).contains(http.statusCode),
          let box = JSONBox.parse(data)
    else { return nil }
    var strings: [String: String] = [:]
    for (key, value) in box.child("strings")?.dictionary ?? [:] {
        if let text = value as? String { strings[key] = text }
    }
    guard !strings.isEmpty else { return nil }
    return .fresh(strings, http.value(forHTTPHeaderField: "ETag"))
}
