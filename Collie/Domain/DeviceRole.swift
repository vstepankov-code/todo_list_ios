import Foundation

enum DeviceRole: String {
    case adult
    case child

    static func fromStored(_ value: String?) -> DeviceRole? {
        guard let value else { return nil }
        return DeviceRole(rawValue: value)
    }
}

func anonGreetingKey(hour: Int) -> String {
    switch hour {
    case 5...11: return "home_greet_morning_anon"
    case 12...17: return "home_greet_day_anon"
    default: return "home_greet_evening_anon"
    }
}

func personTitle(first: String?, surname: String?) -> String {
    let name = first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let family = surname?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    if name.isEmpty { return family }
    if family.isEmpty || name.hasSuffix(family) { return name }
    return "\(name) \(family)"
}
