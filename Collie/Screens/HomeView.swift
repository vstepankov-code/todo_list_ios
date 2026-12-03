import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let state = shell.state
        let child = state.role == .child
        let reviewCount = child ? 0 : state.review.count
        ZStack {
            Wash()
            VStack(spacing: 0) {
                topBar(reviewCount: reviewCount)
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if let home = state.homeMemberName, !home.isEmpty {
                            Button(shell.state.phrases.t("home_return_action", ["name": home])) { shell.askReturn() }
                                .buttonStyle(.plain)
                                .foregroundStyle(colliePalette(scheme).green)
                        }
                        switch state.tab {
                        case .today: todayPage
                        case .tasks: tasksPage
                        case .review: reviewPage
                        case .family: familyPage
                        case .rewards: rewardsPage
                        case .settings: settingsPage
                        case .notifications: reviewPage
                        case .search: searchPage
                        case .profile: profilePage
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 18)
                }
                bottomBar(child: child, reviewCount: reviewCount)
            }
        }
        .sheet(isPresented: overlayPresented) {
            overlaySheet
        }
    }

    private var overlayPresented: Binding<Bool> {
        Binding(
            get: { shell.state.overlay != .none },
            set: { if !$0 { shell.closeOverlay() } }
        )
    }

    @ViewBuilder private var overlaySheet: some View {
        if shell.state.overlay == .language {
            LanguageSheet()
        } else {
            TimezoneSheet()
        }
    }

    private func topBar(reviewCount: Int) -> some View {
        let phrases = shell.state.phrases
        let palette = colliePalette(scheme)
        return HStack(spacing: 6) {
            Text(phrases.t("app_name"))
                .font(.system(size: 26, weight: .heavy))
                .foregroundStyle(palette.ink)
                .lineLimit(1)
            Spacer(minLength: 8)
            tool("bell", phrases.t("tool_notifications"), badge: reviewCount, selected: shell.state.tab == .notifications) {
                shell.openNotifications()
            }
            tool("magnifyingglass", phrases.t("tool_search"), selected: shell.state.tab == .search) {
                shell.openSearch()
            }
            tool("person", shell.state.signedIn ? phrases.t("profile_signed_in") : phrases.t("tool_profile"), marked: shell.state.signedIn, selected: shell.state.tab == .profile) {
                shell.openProfile()
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private func tool(_ symbol: String, _ label: String, badge: Int = 0, marked: Bool = false, selected: Bool, action: @escaping () -> Void) -> some View {
        let palette = colliePalette(scheme)
        let active = marked || selected
        return Button(action: action) {
            ZStack(alignment: .topTrailing) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 42, height: 42)
                    .foregroundStyle(active ? palette.green : palette.ink)
                    .background(active ? palette.green.opacity(0.16) : palette.card, in: Circle())
                    .overlay(Circle().stroke(active ? palette.green : palette.line, lineWidth: active ? 2.5 : 1))
                if badge > 0 {
                    Text(badge > 9 ? "9+" : "\(badge)")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(palette.onGreen)
                        .padding(.horizontal, 4)
                        .frame(minWidth: 16, minHeight: 16)
                        .background(palette.green, in: Capsule())
                        .offset(x: 4, y: -2)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var todayPage: some View {
        let state = shell.state
        let phrases = state.phrases
        let hour = Calendar.current.component(.hour, from: Date())
        let person = personTitle(first: state.viewerName, surname: state.familyName)
        return VStack(alignment: .leading, spacing: 12) {
            PageTitle(text: phrases.t(anonGreetingKey(hour: hour)))
            if !person.isEmpty {
                Text(person).font(.system(size: 20, weight: .semibold)).foregroundStyle(colliePalette(scheme).ink)
            }
            if state.role != .child, state.sessionReady, (state.familyName ?? "").isEmpty, state.needsFamily != false {
                createFamilyCard
            }
            if let error = state.cabinetError, !error.isEmpty {
                Text(phrases.t(error)).foregroundStyle(.red)
            }
            if state.today.isEmpty {
                Text(phrases.t("home_today_none")).foregroundStyle(colliePalette(scheme).muted)
            } else {
                ForEach(state.today) { task in TodayCard(task: task) }
            }
            if state.role != .child, !(state.familyName ?? "").isEmpty {
                PrimaryButton(title: phrases.t("home_add_task_child")) { shell.openAddTask(nil) }
            }
        }
    }

    private var tasksPage: some View {
        let phrases = shell.state.phrases
        return VStack(alignment: .leading, spacing: 12) {
            PageTitle(text: phrases.t("nav_tasks"))
            if shell.state.today.isEmpty {
                Text(phrases.t("tasks_empty")).foregroundStyle(colliePalette(scheme).muted)
            } else {
                ForEach(shell.state.today) { task in TodayCard(task: task) }
            }
            if shell.state.role != .child, !(shell.state.familyName ?? "").isEmpty {
                PrimaryButton(title: phrases.t("home_add_task_child")) { shell.openAddTask(nil) }
            }
        }
    }

    private var reviewPage: some View {
        let phrases = shell.state.phrases
        return VStack(alignment: .leading, spacing: 12) {
            PageTitle(text: phrases.t("nav_review"))
            if let stars = shell.state.reviewNoticeStars {
                Text(phrases.t("review_accepted", ["count": String(stars)])).foregroundStyle(colliePalette(scheme).green)
            }
            if shell.state.review.isEmpty {
                Text(phrases.t("review_empty_friendly")).foregroundStyle(colliePalette(scheme).muted)
            } else {
                ForEach(shell.state.review) { row in
                    CollieCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(row.title).font(.system(size: 18, weight: .semibold))
                            Text(row.name).foregroundStyle(colliePalette(scheme).muted)
                            if row.hasMaterials {
                                PrimaryButton(title: phrases.t("task_open")) { shell.openReviewItem(row) }
                            } else {
                                PrimaryButton(title: phrases.t("review_checked")) { shell.acceptReview(row) }
                            }
                        }
                    }
                }
            }
        }
    }

    private var familyPage: some View {
        let state = shell.state
        if state.profileMemberId != nil { return AnyView(MemberProfileView()) }
        let phrases = state.phrases
        let child = state.role == .child
        let children = state.members.filter(\.isChild)
        let adults = state.members.filter { !$0.isChild }
        return AnyView(VStack(alignment: .leading, spacing: 12) {
            PageTitle(text: phrases.t("nav_family"))
            if !child, state.sessionReady, (state.familyName ?? "").isEmpty, state.needsFamily != false {
                createFamilyCard
            } else {
                if let name = state.familyName, !name.isEmpty {
                    Text(name).foregroundStyle(colliePalette(scheme).muted)
                }
                Text(phrases.t("home_kids")).font(.system(size: 20, weight: .semibold))
                if children.isEmpty {
                    Text(phrases.t("home_no_kids")).foregroundStyle(colliePalette(scheme).muted)
                } else {
                    ForEach(children, id: \.id) { member in MemberCard(member: member, manage: !child) }
                }
                if !adults.isEmpty {
                    Text(phrases.t("family_adults")).font(.system(size: 20, weight: .semibold))
                    ForEach(adults, id: \.id) { member in MemberCard(member: member, manage: !child) }
                }
                if !child, !(state.familyName ?? "").isEmpty {
                    PrimaryButton(title: phrases.t("family_add_footer")) { shell.openAddMember() }
                }
            }
        })
    }

    private var rewardsPage: some View {
        RewardsPage()
    }

    private var settingsPage: some View {
        let phrases = shell.state.phrases
        let zone = shell.state.timeZoneId ?? phrases.t("settings_timezone_system")
        return VStack(alignment: .leading, spacing: 12) {
            PageTitle(text: phrases.t("nav_settings"))
            settingsRow(phrases.t("settings_timezone"), zone) { shell.openTimezone() }
            settingsRow(phrases.t("more_language"), localeName(shell.state.locale, phrases: phrases)) { shell.openLanguage() }
            Link(phrases.t("legal_terms_title"), destination: URL(string: "https://colliestar.com/user-agreement")!)
            Link(phrases.t("legal_privacy_title"), destination: URL(string: "https://colliestar.com/privacy-policy")!)
            Text("\(phrases.t("settings_version")) \(shell.versionName)")
                .foregroundStyle(colliePalette(scheme).muted)
        }
    }

    private var searchPage: some View {
        let query = shell.state.searchQuery
        let items = shell.state.today.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) }
        return VStack(alignment: .leading, spacing: 12) {
            PageTitle(text: shell.state.phrases.t("nav_search"))
            TextField(shell.state.phrases.t("nav_search"), text: Binding(
                get: { shell.state.searchQuery },
                set: { shell.setSearchQuery($0) }
            ))
            .textFieldStyle(.roundedBorder)
            ForEach(items) { task in TodayCard(task: task) }
        }
    }

    private var profilePage: some View {
        ProfileLoginView()
    }

    private var createFamilyCard: some View {
        let phrases = shell.state.phrases
        return CollieCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(phrases.t("family_create_hint")).font(.system(size: 17, weight: .medium))
                PrimaryButton(title: phrases.t("family_create_title")) { shell.openCreateFamily() }
            }
        }
    }

    private func settingsRow(_ title: String, _ value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(colliePalette(scheme).ink)
                Spacer()
                Text(value).foregroundStyle(colliePalette(scheme).muted)
            }
        }
        .buttonStyle(.plain)
    }

    private func bottomBar(child: Bool, reviewCount: Int) -> some View {
        let phrases = shell.state.phrases
        let palette = colliePalette(scheme)
        let tabs: [HomeTab] = child
            ? [.today, .tasks, .family, .rewards, .settings]
            : [.today, .tasks, .review, .family, .rewards, .settings]
        return HStack {
            ForEach(tabs, id: \.self) { tab in
                let selected = shell.state.tab == tab
                Button {
                    shell.selectTab(tab)
                }                 label: {
                    VStack(spacing: 4) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: tabSymbol(tab))
                                .font(.system(size: 18, weight: .semibold))
                                .frame(width: 48, height: 32)
                                .foregroundStyle(selected ? palette.onGreen : palette.muted)
                                .background(selected ? palette.green : Color.clear, in: Capsule())
                            if tab == .review && reviewCount > 0 {
                                Circle()
                                    .fill(selected ? palette.onGreen : palette.green)
                                    .frame(width: 8, height: 8)
                                    .offset(x: 2, y: 2)
                            }
                        }
                        Text(label(tab, phrases: phrases))
                            .font(.system(size: 11, weight: selected ? .semibold : .medium))
                            .foregroundStyle(selected ? palette.green : palette.muted)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .background(palette.card)
    }

    private func tabSymbol(_ tab: HomeTab) -> String {
        switch tab {
        case .today: return "calendar"
        case .tasks: return "checklist"
        case .review: return "checkmark.circle"
        case .family: return "person.2"
        case .rewards: return "gift"
        case .settings: return "gearshape"
        case .notifications: return "bell"
        case .search: return "magnifyingglass"
        case .profile: return "person"
        }
    }

    private func label(_ tab: HomeTab, phrases: Phrases) -> String {
        switch tab {
        case .today: return phrases.t("nav_today")
        case .tasks: return phrases.t("nav_tasks")
        case .review: return phrases.t("nav_review")
        case .family: return phrases.t("nav_family")
        case .rewards: return phrases.t("nav_rewards")
        case .settings: return phrases.t("nav_settings")
        case .notifications: return phrases.t("nav_notifications")
        case .search: return phrases.t("nav_search")
        case .profile: return phrases.t("nav_profile")
        }
    }
}

struct TodayCard: View {
    var task: TodayTask
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme

    @State private var pickMember = false

    private var actionable: [TodayAssignee] {
        let pending = task.pendingAssignees
        if shell.state.role == .child {
            return pending.filter { $0.memberId == shell.state.viewerMemberId }
        }
        return pending
    }

    var body: some View {
        let phrases = shell.state.phrases
        CollieCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    TaskGlyph(key: task.iconKey, title: task.title)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(task.title).font(.system(size: 18, weight: .semibold)).foregroundStyle(colliePalette(scheme).ink)
                        if !task.names.isEmpty {
                            Text(task.names.joined(separator: ", ")).foregroundStyle(colliePalette(scheme).muted)
                        }
                        Text(phrases.t("family_stars", ["count": String(task.stars)]))
                            .foregroundStyle(colliePalette(scheme).green)
                    }
                }
                if actionable.count == 1, let person = actionable.first {
                    PrimaryButton(title: phrases.t("task_done"), enabled: !shell.state.cabinetBusy) {
                        shell.markDone(occurrenceId: task.id, memberId: person.memberId)
                    }
                } else if actionable.count > 1 {
                    PrimaryButton(title: phrases.t("task_done"), enabled: !shell.state.cabinetBusy) {
                        pickMember = true
                    }
                } else if task.done {
                    Text(phrases.t("status_completed")).foregroundStyle(colliePalette(scheme).green)
                }
            }
        }
        .confirmationDialog(phrases.t("task_done_who"), isPresented: $pickMember, titleVisibility: .visible) {
            ForEach(actionable) { person in
                Button(person.name.isEmpty ? phrases.t("task_done") : person.name) {
                    shell.markDone(occurrenceId: task.id, memberId: person.memberId)
                }
            }
            Button(phrases.t("action_cancel"), role: .cancel) {}
        } message: {
            Text(phrases.t("task_done_who_hint"))
        }
    }
}

struct MemberCard: View {
    var member: FamilyMember
    var manage: Bool
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let phrases = shell.state.phrases
        let palette = colliePalette(scheme)
        let subtitle = memberSubtitle(member, viewerKinship: shell.state.viewerKinship, phrases: phrases)
        let letter = member.displayName.trimmingCharacters(in: .whitespacesAndNewlines).first.map { String($0).uppercased() } ?? "?"
        CollieCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Text(letter)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(palette.onGreen)
                        .frame(width: 48, height: 48)
                        .background(palette.green, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(member.displayName)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(palette.ink)
                            if member.isOwner {
                                Text(phrases.t("family_owner_badge"))
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(palette.green)
                            }
                        }
                        if !subtitle.isEmpty {
                            Text(subtitle).foregroundStyle(palette.muted)
                        }
                    }
                    Spacer(minLength: 8)
                    Text(phrases.t("family_stars", ["count": String(member.stars)]))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(palette.ink)
                }
                if manage {
                    HStack(spacing: 8) {
                        MemberAction(symbol: "person.crop.circle", title: phrases.t("member_open_profile")) {
                            shell.openMember(member.id)
                        }
                        if member.isChild {
                            MemberAction(symbol: "calendar.badge.plus", title: phrases.t("home_add_task_child")) {
                                shell.openAddTask(member.id)
                            }
                        }
                        if member.id != shell.state.viewerMemberId, !(member.inviteUrl ?? "").isEmpty {
                            MemberAction(symbol: "qrcode", title: phrases.t("member_invite")) {
                                shell.openInvite(member.id)
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct MemberAction: View {
    var symbol: String
    var title: String
    var action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = colliePalette(scheme)
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .semibold))
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .foregroundStyle(palette.green)
            .background(palette.green.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

struct LanguageSheet: View {
    @EnvironmentObject private var shell: ShellModel

    var body: some View {
        List(AppLocale.supported, id: \.self) { code in
            Button(localeName(code, phrases: shell.state.phrases)) { shell.selectLocale(code) }
        }
    }
}

func localeName(_ code: String, phrases: Phrases) -> String {
    switch code {
    case "ru": return phrases.t("lang_ru")
    case "en": return phrases.t("lang_en")
    case "zh-Hans": return phrases.t("lang_zh")
    case "es": return phrases.t("lang_es")
    default: return code
    }
}

struct TimezoneSheet: View {
    @EnvironmentObject private var shell: ShellModel
    @State private var query = ""

    var body: some View {
        let zones = TimeZone.knownTimeZoneIdentifiers.filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }.prefix(40)
        NavigationStack {
            List {
                Button(shell.state.phrases.t("settings_timezone_system")) { shell.selectZone(nil) }
                ForEach(Array(zones), id: \.self) { zone in
                    Button(zone) { shell.selectZone(zone) }
                }
            }
            .searchable(text: $query)
        }
    }
}
