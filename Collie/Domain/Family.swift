import Foundation

struct FamilyMember: Equatable {
    var id: String
    var displayName: String
    var isChild: Bool
    var gender: String?
    var birthYear: Int?
    var kinship: String?
    var kinshipCustom: String?
    var stars: Int
    var claimed: Bool
    var isOwner: Bool
    var inviteUrl: String?
    var inviteToken: String?
}

func parseFamilyMembers(_ family: JSONBox?) -> [FamilyMember] {
    guard let family else { return [] }
    return family.list("members").compactMap(parseMember)
}

func parseMember(_ box: JSONBox) -> FamilyMember? {
    guard let id = box.string("id"), let name = box.string("display_name") else { return nil }
    return FamilyMember(
        id: id,
        displayName: name,
        isChild: box.bool("is_child") == true,
        gender: box.string("gender"),
        birthYear: box.int("birth_year"),
        kinship: box.string("kinship"),
        kinshipCustom: box.string("kinship_custom"),
        stars: box.int("stars_balance") ?? 0,
        claimed: box.bool("claimed") == true,
        isOwner: box.bool("is_owner") == true,
        inviteUrl: box.string("invite_url"),
        inviteToken: box.string("invite_token")
    )
}

func memberRoleLabel(_ member: FamilyMember, viewerKinship: String?, phrases: Phrases) -> String {
    if !member.isChild {
        if member.kinship == "other", let custom = member.kinshipCustom, !custom.isEmpty { return custom }
        guard let kinship = member.kinship else { return "" }
        return phrases.t("kinship_\(kinship)")
    }
    let key: String
    switch viewerKinship {
    case "mom", "dad":
        switch member.gender {
        case "boy": key = "relation_son"
        case "girl": key = "relation_daughter"
        default: key = "member_child"
        }
    case "grandma", "grandpa", "great_grandma", "great_grandpa":
        switch member.gender {
        case "boy": key = "relation_grandson"
        case "girl": key = "relation_granddaughter"
        default: key = "relation_grandchild"
        }
    default:
        return ""
    }
    return phrases.t(key)
}

func memberSubtitle(_ member: FamilyMember, viewerKinship: String?, phrases: Phrases) -> String {
    var bits: [String] = []
    let role = memberRoleLabel(member, viewerKinship: viewerKinship, phrases: phrases)
    if !role.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { bits.append(role) }
    if member.isChild, let year = member.birthYear {
        bits.append(phrases.t("member_born", ["year": String(year)]))
    }
    if !member.claimed { bits.append(phrases.t("family_waiting")) }
    return bits.joined(separator: " · ")
}
