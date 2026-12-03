import Foundation

struct GuestSessionResult {
    var token: String
    var role: DeviceRole?
    var needsFamily: Bool
    var familyName: String?
    var members: [FamilyMember] = []
    var viewerKinship: String?
    var viewerName: String?
    var viewerMemberId: String?
    var signedIn: Bool = false
    var email: String?
    var actingAsChild: Bool = false
    var homeMemberName: String?
    var starsBalance: Int = 0
    var hasPin: Bool = false
}

private struct SessionPayload {
    var accessToken: String?
    var isChild: Bool?
    var needsFamily: Bool?
    var familyName: String?
    var members: [FamilyMember] = []
    var viewerKinship: String?
    var viewerName: String?
    var viewerMemberId: String?
    var isGuest: Bool?
    var email: String?
    var actingAsChild: Bool = false
    var homeMemberName: String?
    var starsBalance: Int = 0
    var hasPin: Bool = false
}

final class GuestSession {
    let baseURL: String
    private(set) var lastErrorKey: String?
    private let defaults = UserDefaults.standard
    private let tokenKey = "collie.access_token"
    private let emailKey = "account_email"
    private let signedInKey = "account_signed_in"

    init(baseURL: String = "https://colliestar.com/") {
        self.baseURL = baseURL
    }

    func deviceId() -> String { DeviceIdentity.id() }

    func restore(locale: String) async -> GuestSessionResult? {
        lastErrorKey = nil
        if let token = readToken() {
            if let me = await getMe(token: token, locale: locale), let saved = remember(me, fallback: token) {
                return saved
            }
            if lastErrorKey == "error_unreachable" { return offline(token) }
        }
        let body: [String: Any] = ["device_id": deviceId(), "preferred_language": locale]
        guard let guest = await post(path: "api/v1/auth/guest", body: body, token: nil, locale: locale) else {
            return readToken().map(offline)
        }
        return remember(guest, fallback: nil)
    }

    func chooseRole(_ role: DeviceRole, locale: String) async -> GuestSessionResult? {
        guard let token = await savedOrRestoredToken(locale: locale) else { return nil }
        guard let body = await post(
            path: "api/v1/auth/role",
            body: ["is_child": role == .child],
            token: token,
            locale: locale
        ) else { return nil }
        return remember(body, fallback: nil)
    }

    func createFamily(name: String, founderName: String, kinship: String, kinshipCustom: String?, locale: String) async -> GuestSessionResult? {
        lastErrorKey = nil
        guard let adult = await ensureAdult(locale: locale) else { return nil }
        if !adult.needsFamily { return adult }
        if let created = await postFamily(name: name, founderName: founderName, kinship: kinship, kinshipCustom: kinshipCustom, token: adult.token, locale: locale) {
            return created
        }
        if lastErrorKey != "error_not_authenticated" { return nil }
        clearToken()
        guard let again = await ensureAdult(locale: locale) else { return nil }
        return await postFamily(name: name, founderName: founderName, kinship: kinship, kinshipCustom: kinshipCustom, token: again.token, locale: locale)
    }

    func addMember(isChild: Bool, name: String, kinship: String, kinshipCustom: String?, gender: String?, age: Int?, locale: String) async -> GuestSessionResult? {
        lastErrorKey = nil
        let body: [String: Any] = [
            "display_name": name,
            "is_child": isChild,
            "kinship": kinship,
            "kinship_custom": kinshipCustom as Any? ?? NSNull(),
            "gender": gender as Any? ?? NSNull(),
            "age": age as Any? ?? NSNull(),
        ]
        guard await authorized(locale: locale, { token in
            await self.postJSON(path: "api/v1/families/me/members", body: body, token: token, locale: locale)
        }) != nil else { return nil }
        return await restore(locale: locale)
    }

    func createTask(body: [String: Any], locale: String) async -> Bool {
        lastErrorKey = nil
        return await authorized(locale: locale, { token in
            await self.postJSON(path: "api/v1/tasks", body: body, token: token, locale: locale)
        }) != nil
    }

    func today(locale: String) async -> [TodayTask]? {
        guard let token = readToken(), let payload = await getJSON(path: "api/v1/today", token: token, locale: locale) else { return nil }
        return parseToday(payload)
    }

    func review(locale: String, zone: TimeZone = .current) async -> [ReviewRow]? {
        guard let token = readToken(), let payload = await getJSON(path: "api/v1/review", token: token, locale: locale) else { return nil }
        return parseReview(payload, zone: zone)
    }

    func rewards(locale: String, includeInactive: Bool = false) async -> [RewardItem]? {
        guard let token = readToken() else { return nil }
        let path = includeInactive ? "api/v1/rewards?include_inactive=true" : "api/v1/rewards"
        guard let payload = await getJSON(path: path, token: token, locale: locale) else { return nil }
        return parseRewards(payload)
    }

    func saveReward(rewardId: String?, title: String, description: String, starCost: Int, stock: Int?, perMemberLimit: Int?, locale: String) async -> String? {
        lastErrorKey = nil
        guard let token = readToken() else { return nil }
        let body: [String: Any] = [
            "title": title,
            "description": description,
            "star_cost": starCost,
            "stock": stock as Any? ?? NSNull(),
            "per_member_limit": perMemberLimit as Any? ?? NSNull(),
        ]
        let saved: JSONBox?
        if let rewardId, !rewardId.isEmpty {
            saved = await send(method: "PATCH", path: "api/v1/rewards/\(rewardId)", body: body, token: token, locale: locale)
        } else {
            saved = await postJSON(path: "api/v1/rewards", body: body, token: token, locale: locale)
        }
        return saved?.string("id")
    }

    func uploadRewardPhoto(rewardId: String, bytes: Data, fileName: String, contentType: String, locale: String) async -> Bool {
        await upload(path: "api/v1/rewards/\(rewardId)/photos", bytes: bytes, fileName: fileName, contentType: contentType, locale: locale)
    }

    func deactivateReward(rewardId: String, locale: String) async -> Bool {
        lastErrorKey = nil
        guard let token = readToken() else { return false }
        return await send(method: "DELETE", path: "api/v1/rewards/\(rewardId)", body: nil, token: token, locale: locale) != nil
    }

    func deleteRewardPhoto(rewardId: String, photoId: String, locale: String) async -> Bool {
        lastErrorKey = nil
        guard let token = readToken() else { return false }
        return await send(method: "DELETE", path: "api/v1/rewards/\(rewardId)/photos/\(photoId)", body: nil, token: token, locale: locale) != nil
    }

    func approveReview(occurrenceId: String, memberId: String, locale: String) async -> Bool {
        await postAction(path: "api/v1/occurrences/\(occurrenceId)/approve", body: ["member_id": memberId], locale: locale)
    }

    func returnReview(occurrenceId: String, memberId: String, note: String, locale: String) async -> Bool {
        await postAction(
            path: "api/v1/occurrences/\(occurrenceId)/return",
            body: ["member_id": memberId, "note": note],
            locale: locale
        )
    }

    func memberProfile(memberId: String, period: String, locale: String) async -> JSONBox? {
        lastErrorKey = nil
        guard let token = await savedOrRestoredToken(locale: locale) else { return nil }
        return await getJSON(path: "api/v1/members/\(memberId)/profile?period=\(period)", token: token, locale: locale)
    }

    func inviteQr(token: String) async -> Data? {
        if token.isEmpty { return nil }
        guard let url = endpoint("api/v1/invites/\(token)/qr") else { return nil }
        var request = URLRequest(url: url)
        request.setValue(deviceId(), forHTTPHeaderField: "X-Device-Id")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode)
        else { return nil }
        return data
    }

    func proofBytes(path: String) async -> Data? {
        guard let token = readToken() else { return nil }
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        let relative = trimmed.hasPrefix("/") ? String(trimmed.dropFirst()) : trimmed
        if relative.isEmpty { return nil }
        guard let url = endpoint(relative) else { return nil }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(deviceId(), forHTTPHeaderField: "X-Device-Id")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode)
        else { return nil }
        return data
    }

    func enterMember(memberId: String, pin: String?, locale: String) async -> GuestSessionResult? {
        lastErrorKey = nil
        guard let token = readToken() else { return nil }
        let body: [String: Any] = pin?.isEmpty == false ? ["pin": pin ?? ""] : [:]
        guard let payload = await post(path: "api/v1/families/me/members/\(memberId)/enter", body: body, token: token, locale: locale) else {
            return nil
        }
        return remember(payload, fallback: nil)
    }

    func setPin(pin: String, confirm: String, locale: String, currentPin: String? = nil) async -> Bool {
        lastErrorKey = nil
        guard let token = readToken() else { return false }
        var fields: [String: Any] = ["pin": pin, "pin_confirm": confirm]
        if let currentPin, !currentPin.isEmpty { fields["current_pin"] = currentPin }
        return await postJSON(path: "api/v1/auth/pin", body: fields, token: token, locale: locale) != nil
    }

    func returnParent(pin: String, locale: String) async -> GuestSessionResult? {
        lastErrorKey = nil
        guard let token = readToken() else { return nil }
        guard let payload = await post(path: "api/v1/auth/return-parent", body: ["pin": pin], token: token, locale: locale) else {
            return nil
        }
        return remember(payload, fallback: nil)
    }

    func completeOccurrence(occurrenceId: String, locale: String, note: String? = nil, memberId: String? = nil) async -> Int? {
        lastErrorKey = nil
        guard let token = readToken() else { return nil }
        var body: [String: Any] = [:]
        if let note, !note.isEmpty { body["note"] = note }
        if let memberId, !memberId.isEmpty { body["member_id"] = memberId }
        guard let obj = await postJSON(path: "api/v1/occurrences/\(occurrenceId)/complete", body: body, token: token, locale: locale) else {
            return nil
        }
        return obj.int("stars_balance") ?? 0
    }

    func uploadProof(occurrenceId: String, bytes: Data, fileName: String, contentType: String, locale: String) async -> Bool {
        await upload(path: "api/v1/occurrences/\(occurrenceId)/attachments", bytes: bytes, fileName: fileName, contentType: contentType, locale: locale)
    }

    func redeemReward(rewardId: String, locale: String, memberId: String? = nil) async -> Bool {
        lastErrorKey = nil
        guard let token = readToken() else { return false }
        let body: [String: Any] = (memberId?.isEmpty == false) ? ["member_id": memberId ?? ""] : [:]
        return await postJSON(path: "api/v1/rewards/\(rewardId)/redeem", body: body, token: token, locale: locale) != nil
    }

    func refreshStars(locale: String) async -> Int? {
        guard let token = readToken() else { return nil }
        return await getMe(token: token, locale: locale)?.starsBalance
    }

    func reload(locale: String) async -> GuestSessionResult? {
        lastErrorKey = nil
        guard let token = readToken(), let me = await getMe(token: token, locale: locale) else { return nil }
        return remember(me, fallback: token)
    }

    func requestCode(email: String, locale: String) async -> Bool {
        lastErrorKey = nil
        let body: [String: Any] = ["email": email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()]
        return await postJSON(path: "api/v1/auth/request-code", body: body, token: readToken(), locale: locale) != nil
    }

    func verifyLogin(email: String, code: String, name: String?, locale: String) async -> GuestSessionResult? {
        lastErrorKey = nil
        var fields: [String: Any] = [
            "email": email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            "code": code.trimmingCharacters(in: .whitespacesAndNewlines),
            "preferred_language": locale,
        ]
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmed.isEmpty { fields["display_name"] = trimmed }
        guard let payload = await post(path: "api/v1/auth/verify", body: fields, token: readToken(), locale: locale) else {
            return nil
        }
        return remember(payload, fallback: nil)
    }

    func savedSignedIn() -> Bool {
        guard let email = readEmail(), !email.isEmpty else { return false }
        return defaults.bool(forKey: signedInKey)
    }

    func savedEmail() -> String? { savedSignedIn() ? readEmail() : nil }

    func rememberedEmail() -> String? { readEmail() }

    private func savedOrRestoredToken(locale: String) async -> String? {
        if let token = readToken() { return token }
        return await restore(locale: locale)?.token
    }

    private func ensureAdult(locale: String) async -> GuestSessionResult? {
        if readToken() == nil { _ = await restore(locale: locale) }
        if let role = await chooseRole(.adult, locale: locale) { return role }
        if lastErrorKey != "error_not_authenticated" { return nil }
        clearToken()
        _ = await restore(locale: locale)
        return await chooseRole(.adult, locale: locale)
    }

    private func postFamily(name: String, founderName: String, kinship: String, kinshipCustom: String?, token: String, locale: String) async -> GuestSessionResult? {
        let body: [String: Any] = [
            "name": name,
            "founder_name": founderName,
            "kinship": kinship,
            "kinship_custom": kinshipCustom as Any? ?? NSNull(),
        ]
        if let created = await post(path: "api/v1/families", body: body, token: token, locale: locale) {
            guard var saved = remember(created, fallback: nil) else { return nil }
            saved.needsFamily = false
            saved.familyName = created.familyName ?? name
            return saved
        }
        if lastErrorKey == "error_already_in_family" || lastErrorKey == "error_already_owns_family" {
            guard var saved = await restore(locale: locale) else { return nil }
            lastErrorKey = nil
            saved.needsFamily = false
            return saved
        }
        return nil
    }

    private func postAction(path: String, body: [String: Any], locale: String) async -> Bool {
        lastErrorKey = nil
        return await authorized(locale: locale, { token in
            await self.postJSON(path: path, body: body, token: token, locale: locale)
        }) != nil
    }

    private func authorized(locale: String, _ call: (String) async -> JSONBox?) async -> JSONBox? {
        var token = readToken()
        if token == nil { token = await restore(locale: locale)?.token }
        guard let token else {
            lastErrorKey = "error_not_authenticated"
            return nil
        }
        if let body = await call(token) { return body }
        if lastErrorKey != "error_not_authenticated" { return nil }
        clearToken()
        guard let again = await restore(locale: locale)?.token else { return nil }
        return await call(again)
    }

    private func remember(_ payload: SessionPayload, fallback: String?) -> GuestSessionResult? {
        let token = payload.accessToken?.nilIfBlank ?? fallback?.nilIfBlank
        guard let token else {
            if lastErrorKey == nil { lastErrorKey = "error_unreachable" }
            return nil
        }
        writeToken(token)
        let account = resolveAccount(payload)
        writeAccount(email: account.email, signedIn: account.signedIn)
        return GuestSessionResult(
            token: token,
            role: roleOf(payload.isChild),
            needsFamily: payload.needsFamily != false,
            familyName: payload.familyName,
            members: payload.members,
            viewerKinship: payload.viewerKinship,
            viewerName: payload.viewerName,
            viewerMemberId: payload.viewerMemberId,
            signedIn: account.signedIn,
            email: account.email,
            actingAsChild: payload.actingAsChild,
            homeMemberName: payload.homeMemberName,
            starsBalance: payload.starsBalance,
            hasPin: payload.hasPin
        )
    }

    private func getMe(token: String, locale: String) async -> SessionPayload? {
        guard let url = endpoint("api/v1/auth/me") else { return nil }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(locale, forHTTPHeaderField: "X-App-Locale")
        request.setValue(deviceId(), forHTTPHeaderField: "X-Device-Id")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { return nil }
            if http.statusCode == 401 {
                clearToken()
                return nil
            }
            guard (200..<300).contains(http.statusCode), let box = JSONBox.parse(data) else { return nil }
            return readPayload(box)
        } catch {
            lastErrorKey = "error_unreachable"
            return nil
        }
    }

    private func getJSON(path: String, token: String, locale: String) async -> JSONBox? {
        guard let url = endpoint(path) else { return nil }
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(locale, forHTTPHeaderField: "X-App-Locale")
        request.setValue(deviceId(), forHTTPHeaderField: "X-Device-Id")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { return nil }
            if http.statusCode == 401 { clearToken() }
            guard (200..<300).contains(http.statusCode) else {
                lastErrorKey = sessionErrorKey(data)
                return nil
            }
            return JSONBox.parse(data) ?? JSONBox(value: [String: Any]())
        } catch {
            lastErrorKey = "error_unreachable"
            return nil
        }
    }

    private func post(path: String, body: [String: Any], token: String?, locale: String) async -> SessionPayload? {
        guard let obj = await postJSON(path: path, body: body, token: token, locale: locale) else { return nil }
        return readPayload(obj)
    }

    private func postJSON(path: String, body: [String: Any], token: String?, locale: String) async -> JSONBox? {
        await send(method: "POST", path: path, body: body, token: token, locale: locale)
    }

    private func send(method: String, path: String, body: [String: Any]?, token: String?, locale: String) async -> JSONBox? {
        guard let url = endpoint(path) else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(locale, forHTTPHeaderField: "X-App-Locale")
        request.setValue(deviceId(), forHTTPHeaderField: "X-Device-Id")
        if let token, !token.isEmpty { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if method != "DELETE" {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = JSONBox.data(from: body ?? [:])
        }
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { return nil }
            guard (200..<300).contains(http.statusCode) else {
                lastErrorKey = sessionErrorKey(data)
                return nil
            }
            if data.isEmpty { return JSONBox(value: [String: Any]()) }
            return JSONBox.parse(data) ?? JSONBox(value: [String: Any]())
        } catch {
            lastErrorKey = "error_unreachable"
            return nil
        }
    }

    private func upload(path: String, bytes: Data, fileName: String, contentType: String, locale: String) async -> Bool {
        lastErrorKey = nil
        guard let token = readToken(), let url = endpoint(path) else { return false }
        let boundary = "Collie\(UUID().uuidString.replacingOccurrences(of: "-", with: ""))"
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(locale, forHTTPHeaderField: "X-App-Locale")
        request.setValue(deviceId(), forHTTPHeaderField: "X-Device-Id")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        var payload = Data()
        payload.append("--\(boundary)\r\n".data(using: .utf8)!)
        payload.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(fileName)\"\r\n".data(using: .utf8)!)
        payload.append("Content-Type: \(contentType)\r\n\r\n".data(using: .utf8)!)
        payload.append(bytes)
        payload.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        request.httpBody = payload
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                lastErrorKey = sessionErrorKey(data)
                return false
            }
            return true
        } catch {
            lastErrorKey = "error_unreachable"
            return false
        }
    }

    private func readPayload(_ box: JSONBox) -> SessionPayload {
        let family = box.child("family")
        let member = box.child("member")
        let home = box.child("home_member")
        let user = box.child("user")
        return SessionPayload(
            accessToken: box.string("access_token"),
            isChild: box.bool("is_child") ?? member?.bool("is_child"),
            needsFamily: box.bool("needs_family") ?? (family == nil),
            familyName: family?.string("name"),
            members: parseFamilyMembers(family),
            viewerKinship: member?.string("kinship"),
            viewerName: member?.string("display_name"),
            viewerMemberId: member?.string("id"),
            isGuest: box.bool("is_guest") ?? user?.bool("is_guest"),
            email: user?.string("email"),
            actingAsChild: box.bool("acting_as_child") == true,
            homeMemberName: home?.string("display_name"),
            starsBalance: member?.int("stars_balance") ?? 0,
            hasPin: box.bool("has_pin") == true
        )
    }

    private func offline(_ token: String) -> GuestSessionResult {
        let email = savedEmail()
        return GuestSessionResult(token: token, role: nil, needsFamily: false, signedIn: email != nil, email: email)
    }

    private func resolveAccount(_ payload: SessionPayload) -> (email: String?, signedIn: Bool) {
        let saved = readEmail()
        switch payload.isGuest {
        case true:
            return ((payload.email?.nilIfBlank ?? saved), false)
        case false:
            let email = payload.email?.nilIfBlank ?? saved
            return (email, email != nil)
        case nil:
            return (saved, saved?.isEmpty == false && defaults.bool(forKey: signedInKey))
        }
    }

    private func roleOf(_ isChild: Bool?) -> DeviceRole? {
        switch isChild {
        case true: return .child
        case false: return .adult
        case nil: return nil
        }
    }

    private func endpoint(_ path: String) -> URL? {
        var root = baseURL
        if !root.hasSuffix("/") { root += "/" }
        return URL(string: root + path)
    }

    private func readToken() -> String? { defaults.string(forKey: tokenKey)?.nilIfBlank }

    private func writeToken(_ token: String) { defaults.set(token, forKey: tokenKey) }

    private func clearToken() { defaults.removeObject(forKey: tokenKey) }

    private func readEmail() -> String? { defaults.string(forKey: emailKey)?.nilIfBlank }

    private func writeAccount(email: String?, signedIn: Bool) {
        if let email, !email.isEmpty {
            defaults.set(email, forKey: emailKey)
            defaults.set(signedIn, forKey: signedInKey)
        } else {
            defaults.removeObject(forKey: emailKey)
            defaults.set(false, forKey: signedInKey)
        }
    }
}

private extension String {
    var nilIfBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

}
