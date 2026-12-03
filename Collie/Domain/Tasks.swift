import Foundation

struct TaskDraft: Equatable {
    var title: String = ""
    var instruction: String = ""
    var memberIds: [String] = []
    var collective: Bool = false
    var scheduleType: String = "today"
    var dueDate: String = ""
    var startDate: String = ""
    var endDate: String = ""
    var dueTime: String = ""
    var recurrenceKind: String = "daily"
    var recurrenceDays: [Int] = []
    var dailyCheckIn: Bool = false
    var proofKinds: [String] = ["mark"]
    var needsReview: Bool = true
    var stars: Int = 1
    var iconKey: String = "spark"
    var iconSource: String = "auto"
}

struct TodayAssignee: Equatable, Identifiable {
    var id: String { memberId }
    var memberId: String
    var name: String
    var isChild: Bool
    var status: String
}

struct TodayTask: Equatable, Identifiable {
    var id: String
    var title: String
    var names: [String]
    var assignees: [TodayAssignee] = []
    var stars: Int
    var status: String = ""
    var proofType: String = "mark"
    var needsReview: Bool = false
    var iconKey: String?
    var done: Bool { status == "completed" }

    var pendingAssignees: [TodayAssignee] {
        assignees.filter { canMarkStatus($0.status) }
    }
}

func canMarkStatus(_ status: String) -> Bool {
    status != "approved" && status != "completed" && status != "submitted"
}

struct ReportUpload: Equatable, Identifiable {
    var id: String { uri }
    var uri: String
    var name: String
    var mime: String
    var kind: String
    var data: Data
}

func reportWizardSteps(proofType: String) -> [String] {
    let raw = proofType.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    let value = raw.isEmpty ? "mark" : raw
    if value == "photo_or_video" { return ["media", "summary"] }
    let selected = Set(value.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })
    return ["text", "photo", "video"].filter { selected.contains($0) } + ["summary"]
}

struct RewardPhoto: Equatable, Identifiable {
    var id: String
    var url: String
}

struct RewardPurchase: Equatable, Identifiable {
    var id: String
    var memberId: String
    var name: String
    var stars: Int
    var createdAt: String?
}

struct RewardItem: Equatable, Identifiable {
    var id: String
    var title: String
    var stars: Int
    var description: String?
    var stock: Int?
    var remaining: Int?
    var perMemberLimit: Int?
    var active: Bool = true
    var photos: [RewardPhoto] = []
    var purchases: [RewardPurchase] = []
    var createdAt: String?
    var redeemedCount: Int = 0
}

struct RewardFormInput {
    var title: String
    var description: String
    var starCost: Int
    var stock: Int?
    var perMemberLimit: Int?
    var photos: [ReportUpload]
}

struct TaskErrors: Equatable {
    var title: String?
    var assignees: String?
    var schedule: String?
    var stars: String?

    func forStep(_ step: Int) -> String? {
        switch step {
        case 0: return title
        case 1: return assignees
        case 2: return schedule
        case 5: return stars
        default: return nil
        }
    }

    func first() -> String? { title ?? assignees ?? schedule ?? stars }
}

func defaultTaskDraft(members: [FamilyMember], preselectId: String? = nil) -> TaskDraft {
    let children = members.filter(\.isChild).map(\.id)
    let ids: [String]
    if let preselectId, members.contains(where: { $0.id == preselectId }) {
        ids = [preselectId]
    } else {
        ids = children
    }
    return TaskDraft(memberIds: ids)
}

func taskWizardSteps(assigneeCount: Int) -> [Int] {
    let steps = [0, 1, 2, 3, 4, 5, 6]
    return assigneeCount > 1 ? steps : steps.filter { $0 != 3 }
}

func moveTaskWizardStep(step: Int, assigneeCount: Int, forward: Bool) -> Int {
    let steps = taskWizardSteps(assigneeCount: assigneeCount)
    guard let index = steps.firstIndex(of: step) else {
        if forward { return steps.first { $0 > step } ?? steps.last ?? step }
        return steps.last { $0 < step } ?? steps.first ?? step
    }
    let target = forward ? index + 1 : index - 1
    if steps.indices.contains(target) { return steps[target] }
    return step
}

func showAllChildren(_ members: [FamilyMember]) -> Bool { members.filter(\.isChild).count >= 2 }
func showAllAdults(_ members: [FamilyMember]) -> Bool { members.filter { !$0.isChild }.count >= 2 }
func showWholeFamily(_ members: [FamilyMember]) -> Bool { showAllChildren(members) || showAllAdults(members) }

func assigneeScope(members: [FamilyMember], selectedIds: [String]) -> String {
    let selected = Set(selectedIds)
    let children = members.filter(\.isChild)
    let adults = members.filter { !$0.isChild }
    let allKids = !children.isEmpty && children.allSatisfy { selected.contains($0.id) }
    let allGrown = !adults.isEmpty && adults.allSatisfy { selected.contains($0.id) }
    let noKids = children.allSatisfy { !selected.contains($0.id) }
    let noGrown = adults.allSatisfy { !selected.contains($0.id) }
    if showWholeFamily(members), !members.isEmpty, selected.count == members.count { return "whole_family" }
    if showAllChildren(members), allKids, noGrown { return "all_children" }
    if showAllAdults(members), allGrown, noKids { return "all_adults" }
    return "members"
}

func toggleGroup(members: [FamilyMember], selectedIds: [String], child: Bool?) -> [String] {
    var selected = Set(selectedIds)
    let group: [FamilyMember]
    switch child {
    case .none: group = members
    case .some(true): group = members.filter(\.isChild)
    case .some(false): group = members.filter { !$0.isChild }
    }
    let on = !group.isEmpty && group.allSatisfy { selected.contains($0.id) }
    if on {
        group.forEach { selected.remove($0.id) }
    } else {
        group.forEach { selected.insert($0.id) }
    }
    return members.map(\.id).filter { selected.contains($0) }
}

func toggleMember(members: [FamilyMember], selectedIds: [String], id: String) -> [String] {
    var selected = Set(selectedIds)
    if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    return members.map(\.id).filter { selected.contains($0) }
}

func toggleProof(kinds: [String], kind: String) -> [String] {
    var next = Set(kinds)
    if next.contains(kind) { next.remove(kind) } else { next.insert(kind) }
    let ordered = ["mark", "photo", "video", "text"].filter { next.contains($0) }
    return ordered.isEmpty ? ["mark"] : ordered
}

func encodeProof(_ kinds: [String]) -> String {
    let extras = ["photo", "video", "text"].filter { kinds.contains($0) }
    return extras.isEmpty ? "mark" : extras.joined(separator: ",")
}

func validateTask(_ draft: TaskDraft) -> TaskErrors {
    TaskErrors(
        title: draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "error_validation" : nil,
        assignees: draft.memberIds.isEmpty ? "task_assigned_none" : nil,
        schedule: scheduleError(draft),
        stars: draft.stars < 0 ? "error_validation" : nil
    )
}

func taskBody(draft: TaskDraft, members: [FamilyMember]) -> [String: Any] {
    let schedule = draft.scheduleType
    let recurring = schedule == "recurring"
    let days = recurring ? Array(Set(draft.recurrenceDays)).sorted() : []
    let dueDate: Any = (schedule == "date" && !draft.dueDate.isEmpty) ? draft.dueDate : NSNull()
    let startDate: Any = (schedule == "range" && !draft.startDate.isEmpty) ? draft.startDate : NSNull()
    let endDate: Any = (schedule == "range" && !draft.endDate.isEmpty) ? draft.endDate : NSNull()
    let dueTime: Any = draft.dueTime.isEmpty ? NSNull() : draft.dueTime
    let recurrenceKind: Any = recurring ? draft.recurrenceKind : NSNull()
    let daily: Bool
    switch schedule {
    case "recurring": daily = true
    case "range": daily = draft.dailyCheckIn
    default: daily = false
    }
    let icon = draft.iconSource == "manual" ? taskIcon(draft.iconKey).key : suggestTaskIcon(draft.title)
    return [
        "title": draft.title.trimmingCharacters(in: .whitespacesAndNewlines),
        "instruction": draft.instruction.trimmingCharacters(in: .whitespacesAndNewlines),
        "scope": assigneeScope(members: members, selectedIds: draft.memberIds),
        "member_ids": draft.memberIds,
        "collective": draft.collective && draft.memberIds.count > 1,
        "schedule_type": schedule,
        "due_date": dueDate,
        "start_date": startDate,
        "end_date": endDate,
        "due_time": dueTime,
        "recurrence_kind": recurrenceKind,
        "recurrence_days": days,
        "daily_check_in": daily,
        "proof_type": encodeProof(draft.proofKinds),
        "needs_review": draft.needsReview,
        "star_reward": max(0, draft.stars),
        "icon_key": icon,
        "icon_source": draft.iconSource == "manual" ? "manual" : "auto",
    ]
}

func assigneeSummary(members: [FamilyMember], selectedIds: [String], phrases: Phrases, locale: String) -> String {
    if selectedIds.isEmpty { return phrases.t("task_assigned_none") }
    switch assigneeScope(members: members, selectedIds: selectedIds) {
    case "whole_family":
        return phrases.t("task_assigned_to", ["names": phrases.t("task_whole_family")])
    case "all_children":
        return phrases.t("task_assigned_to", ["names": phrases.t("task_all_children")])
    case "all_adults":
        return phrases.t("task_assigned_to", ["names": phrases.t("task_all_adults")])
    default:
        let names = members.filter { selectedIds.contains($0.id) }.map(\.displayName)
        return phrases.t("task_assigned_to", ["names": joinNames(names, locale: locale)])
    }
}

func scheduleSummary(draft: TaskDraft, phrases: Phrases, formatDate: (String) -> String = { $0 }) -> String {
    let label: String
    switch draft.scheduleType {
    case "none":
        label = phrases.t("task_due_none")
    case "date":
        label = draft.dueDate.isEmpty
            ? phrases.t("task_due_date")
            : phrases.t("task_due_on", ["date": formatDate(draft.dueDate)])
    case "range":
        let start = draft.startDate.isEmpty ? "…" : formatDate(draft.startDate)
        let end = draft.endDate.isEmpty ? "…" : formatDate(draft.endDate)
        label = draft.dailyCheckIn ? "\(start) – \(end) · \(phrases.t("task_daily_checkin"))" : "\(start) – \(end)"
    case "recurring":
        switch draft.recurrenceKind {
        case "weekly": label = phrases.t("task_repeat_weekly")
        case "selected_days": label = phrases.t("task_repeat_days")
        default: label = phrases.t("task_repeat_daily")
        }
    default:
        label = phrases.t("task_due_today")
    }
    return draft.dueTime.isEmpty ? label : "\(label) · \(draft.dueTime)"
}

func proofSummary(draft: TaskDraft, phrases: Phrases) -> String {
    let extras = ["photo", "video", "text"].filter { draft.proofKinds.contains($0) }
    let kinds = extras.isEmpty ? ["mark"] : extras
    return kinds.map { kind in
        phrases.t(proofKey(kind))
    }.joined(separator: " · ")
}

func parseToday(_ root: JSONBox) -> [TodayTask] {
    root.list("items").compactMap { row in
        guard let id = row.string("id"), let title = row.string("title") else { return nil }
        let people = row.list("assignees").compactMap { person -> TodayAssignee? in
            guard let memberId = person.string("member_id") else { return nil }
            return TodayAssignee(
                memberId: memberId,
                name: person.string("display_name") ?? "",
                isChild: person.bool("is_child") == true,
                status: person.string("status") ?? ""
            )
        }
        return TodayTask(
            id: id,
            title: title,
            names: people.map(\.name).filter { !$0.isEmpty },
            assignees: people,
            stars: row.int("star_reward") ?? 0,
            status: row.string("status") ?? "",
            proofType: row.string("proof_type") ?? "mark",
            needsReview: row.bool("needs_review") == true,
            iconKey: row.string("icon_key")
        )
    }
}

func parseRewards(_ root: JSONBox) -> [RewardItem] {
    root.list("items").compactMap { row in
        guard let id = row.string("id"), let title = row.string("title") else { return nil }
        return RewardItem(
            id: id,
            title: title,
            stars: row.int("star_cost") ?? 0,
            description: row.string("description").flatMap { $0.isEmpty ? nil : $0 },
            stock: row.int("stock"),
            remaining: row.int("remaining"),
            perMemberLimit: row.int("per_member_limit"),
            active: row.bool("is_active") != false,
            photos: row.list("photos").compactMap { photo in
                guard let photoId = photo.string("id"), let url = photo.string("url") else { return nil }
                return RewardPhoto(id: photoId, url: url)
            },
            purchases: row.list("redemptions").compactMap { item in
                guard let purchaseId = item.string("id"), let memberId = item.string("member_id") else { return nil }
                return RewardPurchase(
                    id: purchaseId,
                    memberId: memberId,
                    name: item.string("display_name") ?? "",
                    stars: item.int("star_cost") ?? 0,
                    createdAt: item.string("created_at")
                )
            },
            createdAt: row.string("created_at"),
            redeemedCount: row.int("redeemed_count") ?? 0
        )
    }
}

func joinNames(_ names: [String], locale: String) -> String {
    if names.isEmpty { return "" }
    if names.count == 1 { return names[0] }
    let andWord: String
    switch locale {
    case "en": andWord = "and"
    case "es": andWord = "y"
    default: andWord = "и"
    }
    return names.dropLast().joined(separator: ", ") + " " + andWord + " " + names[names.count - 1]
}

func filterRewardArchive(items: [RewardItem], buyerId: String?, period: String, today: Date = Date()) -> [RewardItem] {
    items.compactMap { reward in
        let purchases = reward.purchases.filter { purchase in
            (buyerId == nil || purchase.memberId == buyerId) && rewardMomentInPeriod(purchase.createdAt, period: period, today: today)
        }
        let createdInPeriod = rewardMomentInPeriod(reward.createdAt, period: period, today: today)
        let show: Bool
        if buyerId != nil {
            show = !purchases.isEmpty
        } else if period == "all" {
            show = true
        } else {
            show = createdInPeriod || !purchases.isEmpty
        }
        guard show else { return nil }
        var copy = reward
        copy.purchases = purchases
        return copy
    }
}

func rewardMomentInPeriod(_ iso: String?, period: String, today: Date) -> Bool {
    if period == "all" { return true }
    guard let day = rewardDay(iso) else { return false }
    let calendar = Calendar.current
    let start = calendar.startOfDay(for: today)
    let moment = calendar.startOfDay(for: day)
    switch period {
    case "today":
        return calendar.isDate(moment, inSameDayAs: start)
    case "week":
        guard let from = calendar.date(byAdding: .day, value: -6, to: start) else { return false }
        return moment >= from && moment <= start
    case "month":
        guard let from = calendar.date(byAdding: .day, value: -29, to: start) else { return false }
        return moment >= from && moment <= start
    default:
        return true
    }
}

func formatRewardWhen(_ iso: String?, locale: String) -> String {
    guard let day = rewardDay(iso) else { return "" }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: locale)
    formatter.dateStyle = .medium
    formatter.timeStyle = .none
    return formatter.string(from: day)
}

private func proofKey(_ kind: String) -> String {
    switch kind {
    case "photo": return "task_proof_photo"
    case "video": return "task_proof_video"
    case "text": return "task_proof_text"
    default: return "task_proof_mark"
    }
}

private func scheduleError(_ draft: TaskDraft) -> String? {
    switch draft.scheduleType {
    case "date":
        if draft.dueDate.isEmpty { return "error_due_date_required" }
    case "range":
        guard let start = isoDay(draft.startDate), let end = isoDay(draft.endDate), end >= start else {
            return "error_date_range"
        }
        let days = Calendar.current.dateComponents([.day], from: start, to: end).day ?? 0
        if days > 62 { return "error_date_range" }
    case "recurring":
        let days = Array(Set(draft.recurrenceDays))
        if draft.recurrenceKind == "selected_days", days.isEmpty { return "error_recurrence_days" }
        if draft.recurrenceKind == "weekly", days.count != 1 { return "error_recurrence_days" }
    default:
        break
    }
    return nil
}

private func isoDay(_ text: String) -> Date? {
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = .current
    formatter.dateFormat = "yyyy-MM-dd"
    return formatter.date(from: text)
}

private func rewardDay(_ iso: String?) -> Date? {
    guard let iso, !iso.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
    let fractional = ISO8601DateFormatter()
    fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let date = fractional.date(from: iso) { return date }
    let plain = ISO8601DateFormatter()
    plain.formatOptions = [.withInternetDateTime]
    return plain.date(from: iso)
}
