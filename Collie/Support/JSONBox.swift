import Foundation

struct JSONBox {
    let value: Any

    static func parse(_ data: Data) -> JSONBox? {
        guard let object = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
            return nil
        }
        return JSONBox(value: object)
    }

    static func data(from body: [String: Any]) -> Data? {
        guard JSONSerialization.isValidJSONObject(body) else { return nil }
        return try? JSONSerialization.data(withJSONObject: body)
    }

    var dictionary: [String: Any]? { value as? [String: Any] }

    var list: [JSONBox] {
        (value as? [Any] ?? []).map { JSONBox(value: $0) }
    }

    func child(_ key: String) -> JSONBox? {
        guard let raw = dictionary?[key], !(raw is NSNull) else { return nil }
        return JSONBox(value: raw)
    }

    func list(_ key: String) -> [JSONBox] {
        child(key)?.list ?? []
    }

    func string(_ key: String) -> String? {
        guard let raw = dictionary?[key], !(raw is NSNull) else { return nil }
        return raw as? String
    }

    func bool(_ key: String) -> Bool? {
        guard let number = dictionary?[key] as? NSNumber, !(dictionary?[key] is NSNull) else { return nil }
        guard CFGetTypeID(number) == CFBooleanGetTypeID() else { return nil }
        return number.boolValue
    }

    func int(_ key: String) -> Int? {
        guard let raw = dictionary?[key], !(raw is NSNull) else { return nil }
        if let number = raw as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() { return nil }
            return number.intValue
        }
        if let text = raw as? String { return Int(text) }
        return nil
    }
}

func sessionErrorKey(_ data: Data) -> String {
    guard let box = JSONBox.parse(data), let code = box.string("code"), !code.isEmpty else {
        return "error_unreachable"
    }
    return "error_\(code)"
}
