import Foundation

struct ReviewAttachment: Equatable, Identifiable {
    var id: String { url }
    var kind: String
    var url: String
    var contentType: String?
}

struct ReviewRow: Equatable, Identifiable {
    var id: String { "\(occurrenceId)|\(memberId)" }
    var occurrenceId: String
    var memberId: String
    var title: String
    var instruction: String?
    var name: String
    var note: String?
    var proofType: String
    var stars: Int
    var submittedAt: String?
    var occursOn: String?
    var scheduleType: String?
    var collective: Bool
    var attachments: [ReviewAttachment]
    var group: String

    var hasMaterials: Bool {
        if let note, !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
        return !attachments.isEmpty
    }
}

func parseReview(_ root: JSONBox, today: Date = Date(), zone: TimeZone = .current) -> [ReviewRow] {
    var rows: [ReviewRow] = []
    for item in root.list("items") {
        guard let occurrenceId = item.string("id") else { continue }
        for person in item.list("assignees") {
            guard person.string("status") == "submitted", let memberId = person.string("member_id") else { continue }
            let submittedAt = person.string("completed_at") ?? item.string("submitted_at")
            let attachments = person.list("attachments").compactMap { file -> ReviewAttachment? in
                guard let url = file.string("url") else { return nil }
                return ReviewAttachment(kind: file.string("kind") ?? "", url: url, contentType: file.string("content_type"))
            }
            rows.append(ReviewRow(
                occurrenceId: occurrenceId,
                memberId: memberId,
                title: item.string("title") ?? "",
                instruction: item.string("instruction"),
                name: person.string("display_name") ?? "",
                note: person.string("note"),
                proofType: item.string("proof_type") ?? "mark",
                stars: item.int("star_reward") ?? 0,
                submittedAt: submittedAt,
                occursOn: item.string("occurs_on"),
                scheduleType: item.string("schedule_type"),
                collective: item.string("completion_mode") == "collective",
                attachments: attachments,
                group: reviewGroup(submittedAt, today: today, zone: zone)
            ))
        }
    }
    return rows
}

func reviewGroup(_ submittedAt: String?, today: Date = Date(), zone: TimeZone = .current) -> String {
    guard let day = submittedDay(submittedAt, zone: zone) else { return "earlier" }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    let start = calendar.startOfDay(for: today)
    if calendar.isDate(day, inSameDayAs: start) { return "today" }
    if let yesterday = calendar.date(byAdding: .day, value: -1, to: start), calendar.isDate(day, inSameDayAs: yesterday) {
        return "yesterday"
    }
    return "earlier"
}

func reviewTimingKey(_ row: ReviewRow, today: Date = Date()) -> String {
    if row.scheduleType == "none" { return "task_no_due" }
    guard let raw = row.occursOn, let day = isoDate(raw) else { return "review_on_time" }
    if Calendar.current.startOfDay(for: day) < Calendar.current.startOfDay(for: today) { return "review_late" }
    return "review_on_time"
}

func proofLabel(_ type: String, phrases: Phrases) -> String {
    if type == "photo_or_video" { return phrases.t("task_proof_media") }
    let selected = Set(type.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })
    let kinds = ["mark", "photo", "video", "text"].filter { selected.contains($0) }
    let shown = (kinds.isEmpty ? ["mark"] : kinds).filter { $0 != "mark" }
    let labels = (shown.isEmpty ? ["mark"] : shown)
    return labels.map { kind in
        switch kind {
        case "photo": return phrases.t("task_proof_photo")
        case "video": return phrases.t("task_proof_video")
        case "text": return phrases.t("task_proof_text")
        default: return phrases.t("task_proof_mark")
        }
    }.joined(separator: " · ")
}

private func submittedDay(_ raw: String?, zone: TimeZone) -> Date? {
    let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    if text.isEmpty { return nil }
    if let parsed = isoInstant(text) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.startOfDay(for: parsed)
    }
    return isoDate(String(text.prefix(10)))
}

private func isoInstant(_ text: String) -> Date? {
    let fractional = ISO8601DateFormatter()
    fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let date = fractional.date(from: text) { return date }
    let plain = ISO8601DateFormatter()
    plain.formatOptions = [.withInternetDateTime]
    return plain.date(from: text)
}

private func isoDate(_ text: String) -> Date? {
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = .current
    formatter.dateFormat = "yyyy-MM-dd"
    return formatter.date(from: text)
}
