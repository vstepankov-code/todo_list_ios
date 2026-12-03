import Foundation

struct ProfileTask: Equatable, Identifiable {
    var id: String
    var title: String
    var occursOn: String
    var stars: Int
    var status: String
    var assigneeStatus: String?
    var iconKey: String?

    var isFinished: Bool {
        assigneeStatus == "approved" || status == "completed" || status == "approved"
    }
}

struct ProfileReward: Equatable, Identifiable {
    var id: String
    var title: String
    var stars: Int
}

struct MemberProfile: Equatable {
    var member: FamilyMember
    var items: [ProfileTask]
    var rewards: [ProfileReward]
}

func parseMemberProfile(_ root: JSONBox) -> MemberProfile? {
    guard let memberBox = root.child("member"), let member = parseMember(memberBox) else { return nil }
    let items = root.list("items").compactMap { row -> ProfileTask? in
        guard let id = row.string("id"), let title = row.string("title") else { return nil }
        let mine = row.list("assignees").first { $0.string("member_id") == member.id }
        return ProfileTask(
            id: id,
            title: title,
            occursOn: row.string("occurs_on") ?? "",
            stars: row.int("star_reward") ?? 0,
            status: row.string("status") ?? "",
            assigneeStatus: mine?.string("status"),
            iconKey: row.string("icon_key")
        )
    }
    let rewards = root.list("redemptions").compactMap { row -> ProfileReward? in
        guard let id = row.string("id"), let title = row.string("title") else { return nil }
        return ProfileReward(id: id, title: title, stars: row.int("star_cost") ?? 0)
    }
    return MemberProfile(member: member, items: items, rewards: rewards)
}
