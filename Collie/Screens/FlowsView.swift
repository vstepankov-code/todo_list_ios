import SwiftUI
import UIKit

struct ReviewDetailView: View {
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme
    @State private var note = ""

    private var row: ReviewRow? {
        shell.state.review.first { $0.id == shell.state.reviewFocus }
    }

    var body: some View {
        let phrases = shell.state.phrases
        let palette = colliePalette(scheme)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Button(phrases.t("wizard_close")) { shell.closeReviewItem() }.foregroundStyle(palette.muted)
                if let row {
                    Text(row.title).font(.system(size: 32, weight: .bold))
                    Text(row.name).foregroundStyle(palette.muted)
                    Text(phrases.t(reviewTimingKey(row)))
                    Text(proofLabel(row.proofType, phrases: phrases))
                    if let text = row.note, !text.isEmpty { Text(text) }
                    ForEach(row.attachments) { file in
                        ProofImage(url: file.url)
                    }
                    if shell.state.reviewFixing {
                        Text(phrases.t("review_fix_title"))
                        TextField(phrases.t("review_fix_title"), text: $note, axis: .vertical).textFieldStyle(.roundedBorder)
                        PrimaryButton(title: phrases.t("review_fix_send"), enabled: !shell.state.savingReview) {
                            shell.returnReview(row, note: note)
                        }
                        Button(phrases.t("rewards_cancel")) { shell.cancelReviewFix() }
                    } else {
                        PrimaryButton(title: phrases.t("review_accept"), enabled: !shell.state.savingReview) {
                            shell.acceptReview(row)
                        }
                        Button(phrases.t("review_fix")) { shell.startReviewFix() }
                            .foregroundStyle(palette.green)
                    }
                    if let error = shell.state.reviewError { Text(phrases.t(error)).foregroundStyle(.red) }
                }
            }
            .padding(24)
        }
        .background(palette.paper)
    }
}

struct ReviewQueueView: View {
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let phrases = shell.state.phrases
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Button(phrases.t("wizard_close")) { shell.closeReview() }.foregroundStyle(colliePalette(scheme).muted)
                PageTitle(text: phrases.t("nav_review"))
                ForEach(["today", "yesterday", "earlier"], id: \.self) { group in
                    let rows = shell.state.review.filter { $0.group == group }
                    if !rows.isEmpty {
                        Text(phrases.t(group == "today" ? "review_today" : group == "yesterday" ? "review_yesterday" : "review_earlier"))
                            .font(.system(size: 20, weight: .semibold))
                        ForEach(rows) { row in
                            Button(row.title) { shell.openReviewItem(row) }
                                .font(.system(size: 18, weight: .semibold))
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(colliePalette(scheme).paper)
    }
}

struct RewardsPage: View {
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme
    @State private var redeemId: String?

    var body: some View {
        let phrases = shell.state.phrases
        let archive = shell.state.rewardArchive
        let items = archive
            ? filterRewardArchive(items: shell.state.rewardHistory, buyerId: shell.state.rewardBuyerId, period: shell.state.rewardPeriod)
            : shell.state.rewards.filter(\.active)
        return VStack(alignment: .leading, spacing: 12) {
            PageTitle(text: phrases.t(archive ? "rewards_archive" : "rewards_title"))
            if archive {
                Button(phrases.t("rewards_archive_back")) { shell.closeRewardArchive() }
                FlowChips(
                    [("all", phrases.t("rewards_filter_everyone"))] + shell.state.members.map { ($0.id, $0.displayName) },
                    selected: shell.state.rewardBuyerId ?? "all"
                ) { shell.selectRewardBuyer($0 == "all" ? nil : $0) }
            } else if shell.state.role != .child {
                HStack {
                    Button(phrases.t("rewards_archive")) { shell.openRewardArchive() }
                    Spacer()
                    Button(phrases.t("rewards_add")) { shell.openRewardEditor("new") }
                }
                .foregroundStyle(colliePalette(scheme).green)
            }
            if items.isEmpty {
                Text(phrases.t(archive ? "rewards_archive_empty" : "rewards_soon")).foregroundStyle(colliePalette(scheme).muted)
            }
            ForEach(items) { reward in
                CollieCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(reward.title).font(.system(size: 18, weight: .semibold))
                        if let about = reward.description, !about.isEmpty { Text(about).foregroundStyle(colliePalette(scheme).muted) }
                        Text(phrases.t("family_stars", ["count": String(reward.stars)])).foregroundStyle(colliePalette(scheme).green)
                        if reward.perMemberLimit == 1 {
                            Text(phrases.t("rewards_one_each")).foregroundStyle(colliePalette(scheme).muted)
                        }
                        if shell.state.role != .child, !archive {
                            HStack {
                                Button(phrases.t("rewards_edit")) { shell.openRewardEditor(reward.id) }
                                Button(phrases.t("rewards_delete")) { shell.deleteReward(reward.id) }
                                Button(phrases.t("rewards_redeem")) { redeemId = reward.id }
                            }
                            .foregroundStyle(colliePalette(scheme).green)
                        }
                    }
                }
            }
        }
        .confirmationDialog(phrases.t("rewards_redeem_for"), isPresented: Binding(get: { redeemId != nil }, set: { if !$0 { redeemId = nil } })) {
            ForEach(shell.state.members, id: \.id) { member in
                Button(member.displayName) {
                    if let redeemId { shell.redeemForMember(rewardId: redeemId, memberId: member.id) }
                    self.redeemId = nil
                }
            }
        }
    }
}

struct MemberProfileView: View {
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let phrases = shell.state.phrases
        let profile = shell.state.memberProfile
        VStack(alignment: .leading, spacing: 12) {
            Button(phrases.t("wizard_close")) { shell.closeMember() }.foregroundStyle(colliePalette(scheme).green)
            Text(profile?.member.displayName ?? "").font(.system(size: 32, weight: .bold))
            if let member = profile?.member {
                Text(phrases.t("family_stars", ["count": String(member.stars)])).foregroundStyle(colliePalette(scheme).green)
                if member.id != shell.state.viewerMemberId, !(member.inviteUrl ?? "").isEmpty {
                    Button(phrases.t("member_invite")) { shell.openInvite(member.id) }
                }
                if member.isChild {
                    Button(phrases.t("child_enter")) { shell.enterCabinet(member.id) }
                }
            }
            FlowChips(
                [("today", phrases.t("nav_today")), ("archive", phrases.t("profile_archive")), ("future", phrases.t("profile_future"))],
                selected: shell.state.profilePeriod
            ) { shell.selectProfilePeriod($0) }
            ForEach(profile?.items ?? []) { task in
                HStack {
                    TaskGlyph(key: task.iconKey, title: task.title)
                    Text(task.title)
                    Spacer()
                    if task.isFinished { Image(systemName: "checkmark") }
                }
            }
        }
    }
}

struct ProfileLoginView: View {
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme
    @State private var email = ""
    @State private var code = ""
    @State private var name = ""

    var body: some View {
        let phrases = shell.state.phrases
        let state = shell.state
        VStack(alignment: .leading, spacing: 12) {
            PageTitle(text: phrases.t("nav_profile"))
            if state.signedIn, let mail = state.accountEmail {
                Text(mail).font(.system(size: 18, weight: .semibold))
            } else if state.authCodeSent {
                TextField(phrases.t("auth_code"), text: $code).textFieldStyle(.roundedBorder)
                if state.authNeedsName {
                    TextField(phrases.t("auth_display_name"), text: $name).textFieldStyle(.roundedBorder)
                }
                PrimaryButton(title: phrases.t("auth_verify"), enabled: !state.authBusy) {
                    shell.confirmLogin(code: code, name: name)
                }
                Button(phrases.t("wizard_back")) { shell.resetLogin() }
            } else {
                TextField(phrases.t("auth_email"), text: $email)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                PrimaryButton(title: phrases.t("auth_send_code"), enabled: !state.authBusy) {
                    shell.sendLoginCode(email)
                }
            }
            if let error = state.authError { Text(phrases.t(error)).foregroundStyle(.red) }
        }
        .onAppear { if email.isEmpty { email = state.rememberedEmail ?? "" } }
    }
}

struct ChildHomeView: View {
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let phrases = shell.state.phrases
        let palette = colliePalette(scheme)
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PrimaryButton(title: phrases.t("child_return")) { shell.askReturn() }
                    Text(shell.state.viewerName ?? phrases.t("nav_today"))
                        .font(.system(size: 26, weight: .heavy))
                    Text(phrases.t("family_stars", ["count": String(shell.state.starsBalance)]))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(palette.green.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
                        .foregroundStyle(palette.green)
                    if let error = shell.state.cabinetError { Text(phrases.t(error)).foregroundStyle(.red) }
                    if shell.state.tab == .rewards {
                        ChildRewards()
                    } else {
                        childToday
                    }
                }
                .padding(20)
            }
            HStack {
                childTab(.today, phrases.t("nav_today"), "calendar")
                childTab(.rewards, phrases.t("nav_rewards"), "gift")
            }
            .padding(8)
            .background(palette.card)
        }
        .background(palette.paper)
    }

    private var childToday: some View {
        let phrases = shell.state.phrases
        return VStack(alignment: .leading, spacing: 12) {
            PageTitle(text: phrases.t("nav_today"))
            if shell.state.today.isEmpty {
                Text(phrases.t("today_empty")).foregroundStyle(colliePalette(scheme).muted)
            }
            ForEach(shell.state.today) { task in
                let open = task.status.isEmpty || task.status == "active"
                CollieCard {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            TaskGlyph(key: task.iconKey, title: task.title)
                            Text(task.title).font(.system(size: 18, weight: .semibold))
                        }
                        Text(phrases.t("family_stars", ["count": String(task.stars)])).foregroundStyle(colliePalette(scheme).green)
                        if open {
                            PrimaryButton(title: phrases.t("task_mark_done"), enabled: !shell.state.cabinetBusy) {
                                shell.openReport(task.id)
                            }
                        } else {
                            Text(phrases.t("status_\(task.status)")).foregroundStyle(colliePalette(scheme).muted)
                        }
                    }
                }
            }
        }
    }

    private func childTab(_ tab: HomeTab, _ title: String, _ symbol: String) -> some View {
        let selected = shell.state.tab == tab
        let palette = colliePalette(scheme)
        return Button { shell.selectTab(tab) } label: {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 22, weight: .semibold))
                    .frame(width: 56, height: 32)
                    .foregroundStyle(selected ? palette.onGreen : palette.muted)
                    .background(selected ? palette.green : Color.clear, in: Capsule())
                Text(title)
                    .font(.system(size: 12, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? palette.green : palette.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

struct ChildRewards: View {
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let phrases = shell.state.phrases
        VStack(alignment: .leading, spacing: 12) {
            PageTitle(text: phrases.t("nav_rewards"))
            if shell.state.rewards.isEmpty {
                Text(phrases.t("child_rewards_soon")).foregroundStyle(colliePalette(scheme).muted)
            }
            ForEach(shell.state.rewards.filter(\.active)) { reward in
                CollieCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(reward.title).font(.system(size: 18, weight: .semibold))
                        Text(phrases.t("family_stars", ["count": String(reward.stars)])).foregroundStyle(colliePalette(scheme).green)
                        PrimaryButton(title: phrases.t("rewards_redeem"), enabled: !shell.state.cabinetBusy) {
                            shell.buyReward(reward.id)
                        }
                    }
                }
            }
        }
    }
}

struct PinDialog: View {
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme
    @State private var pin = ""
    @State private var confirm = ""

    var body: some View {
        let phrases = shell.state.phrases
        let palette = colliePalette(scheme)
        let setting = shell.state.pinMode == "set"
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 12) {
                Text(phrases.t(setting ? "pin_set_title" : "pin_enter")).font(.system(size: 22, weight: .bold))
                if setting { Text(phrases.t("pin_set_hint")).foregroundStyle(colliePalette(scheme).muted) }
                SecureField(phrases.t(setting ? "pin_new" : "pin_title"), text: $pin).textFieldStyle(.roundedBorder)
                if setting { SecureField(phrases.t("pin_confirm"), text: $confirm).textFieldStyle(.roundedBorder) }
                if let error = shell.state.pinError { Text(phrases.t(error)).foregroundStyle(.red) }
                PrimaryButton(title: phrases.t(setting ? "pin_save" : "pin_unlock"), enabled: !shell.state.cabinetBusy) {
                    shell.submitPin(pin: pin, confirm: setting ? confirm : pin)
                }
                Button(phrases.t("action_cancel")) { shell.cancelPin() }
                    .frame(maxWidth: .infinity)
            }
            .padding(20)
            .background(palette.card, in: RoundedRectangle(cornerRadius: 24))
            .padding(24)
        }
    }
}

struct InviteSheet: View {
    var member: FamilyMember
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme
    @State private var qr: UIImage?

    var body: some View {
        let phrases = shell.state.phrases
        let palette = colliePalette(scheme)
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea().onTapGesture { shell.closeInvite() }
            VStack(spacing: 12) {
                Text(member.displayName).font(.system(size: 22, weight: .bold))
                if let qr { Image(uiImage: qr).interpolation(.none).resizable().frame(width: 180, height: 180) }
                if let url = member.inviteUrl {
                    ShareLink(item: url) { Text(phrases.t(member.isChild ? "invite_show_qr" : "invite_show_qr_adult")) }
                }
                Button(phrases.t("wizard_close")) { shell.closeInvite() }
            }
            .padding(20)
            .frame(maxWidth: .infinity)
            .background(palette.card, in: RoundedRectangle(cornerRadius: 24))
            .padding(24)
        }
        .task(id: member.inviteToken) {
            guard let token = member.inviteToken, let data = await shell.inviteQr(token), let image = UIImage(data: data) else { return }
            qr = image
        }
    }
}

struct ProofImage: View {
    var url: String
    @EnvironmentObject private var shell: ShellModel
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 240)
            } else {
                ProgressView()
            }
        }
        .task(id: url) {
            guard let data = await shell.proofBytes(url) else { return }
            image = UIImage(data: data)
        }
    }
}
