import Foundation

enum HomeTab: String {
    case today, tasks, review, family, rewards, settings, notifications, search, profile
}

enum HomeOverlay {
    case none, timezone, language
}

struct ShellState {
    var locale: String
    var phrases: Phrases
    var role: DeviceRole?
    var tab: HomeTab = .today
    var overlay: HomeOverlay = .none
    var searchQuery: String = ""
    var timeZoneId: String?
    var viewerName: String?
    var viewerMemberId: String?
    var signedIn: Bool = false
    var accountEmail: String?
    var rememberedEmail: String?
    var authEmail: String = ""
    var authBusy: Bool = false
    var authError: String?
    var authCodeSent: Bool = false
    var authNeedsName: Bool = false
    var rewards: [RewardItem] = []
    var sessionReady: Bool = false
    var creatingFamily: Bool = false
    var needsFamily: Bool?
    var familyName: String?
    var members: [FamilyMember] = []
    var viewerKinship: String?
    var wizardError: String?
    var savingFamily: Bool = false
    var addingMember: Bool = false
    var savingMember: Bool = false
    var memberError: String?
    var addingTask: Bool = false
    var taskPreselect: String?
    var savingTask: Bool = false
    var taskError: String?
    var today: [TodayTask] = []
    var taskSession: Int = 0
    var profileMemberId: String?
    var profilePeriod: String = "today"
    var memberProfile: MemberProfile?
    var inviteMemberId: String?
    var actingAsChild: Bool = false
    var homeMemberName: String?
    var starsBalance: Int = 0
    var hasPin: Bool = false
    var pinMode: String?
    var pinError: String?
    var cabinetBusy: Bool = false
    var cabinetError: String?
    var reportTaskId: String?
    var reviewOpen: Bool = false
    var review: [ReviewRow] = []
    var reviewFocus: String?
    var reviewFixing: Bool = false
    var savingReview: Bool = false
    var reviewError: String?
    var reviewNoticeStars: Int?
    var rewardEditor: String?
    var rewardBusy: Bool = false
    var rewardError: String?
    var rewardArchive: Bool = false
    var rewardHistory: [RewardItem] = []
    var rewardHistoryReady: Bool = false
    var rewardBuyerId: String?
    var rewardPeriod: String = "all"
}

@MainActor
final class ShellModel: ObservableObject {
    @Published var state: ShellState
    let versionName = "1.0.0"

    private let store = CatalogStore()
    private let guests = GuestSession()
    private var packs: [String: [String: String]] = [:]
    private var pendingReports = Set<String>()
    private var todayFetch = 0
    private var pendingEnterMemberId: String?

    init() {
        for code in AppLocale.supported {
            packs[code] = store.cached(code) ?? [:]
        }
        let locale = store.savedLocale() ?? AppLocale.fromDevice()
        state = ShellState(
            locale: locale,
            phrases: Phrases(locale: locale, packs: packs),
            role: store.savedRole(),
            timeZoneId: store.savedZone(),
            signedIn: guests.savedSignedIn(),
            accountEmail: guests.savedEmail(),
            rememberedEmail: guests.rememberedEmail()
        )
        Task {
            await pullAll()
            await restoreGuest()
        }
    }

    func selectRole(_ role: DeviceRole) {
        store.saveRole(role)
        state.role = role
        state.creatingFamily = false
        let locale = state.locale
        Task {
            if let result = await guests.chooseRole(role, locale: locale) { apply(result) }
        }
    }

    func createFamily(founderName: String, familyName: String, kinship: String, kinshipCustom: String?) {
        let locale = state.locale
        state.savingFamily = true
        state.wizardError = nil
        Task {
            let result = await guests.createFamily(
                name: familyName,
                founderName: founderName,
                kinship: kinship,
                kinshipCustom: kinshipCustom,
                locale: locale
            )
            if let result {
                apply(result)
                state.savingFamily = false
                state.wizardError = nil
                state.creatingFamily = false
                state.needsFamily = false
            } else {
                state.savingFamily = false
                state.wizardError = guests.lastErrorKey ?? "error_unreachable"
            }
        }
    }

    func selectTab(_ tab: HomeTab) {
        let acting = state.actingAsChild
        let next: HomeTab = (acting && tab != .today && tab != .rewards) ? .today : tab
        state.tab = next
        state.overlay = .none
        state.profileMemberId = nil
        state.memberProfile = nil
        state.inviteMemberId = nil
        state.cabinetError = nil
        state.rewardArchive = next == .rewards ? state.rewardArchive : false
        state.rewardError = nil
        if (next == .tasks || next == .review || next == .notifications), state.role == .adult, !acting {
            refreshReview()
        }
        if next == .rewards { refreshRewards() }
        if next == .family, !acting { refreshMembers() }
    }

    func enterCabinet(_ memberId: String) {
        if state.cabinetBusy || state.actingAsChild { return }
        let profile = state.memberProfile?.member
        let childMode = state.members.contains { $0.id == memberId && $0.isChild } || (profile?.id == memberId && profile?.isChild == true)
        if childMode && state.hasPin {
            state.cabinetBusy = true
            state.cabinetError = nil
            state.pinError = nil
            Task { await openMemberSession(memberId, pin: nil) }
            return
        }
        pendingEnterMemberId = memberId
        state.pinMode = (childMode || !state.hasPin) ? "set" : "enter"
        state.pinError = nil
        state.cabinetError = nil
    }

    func askReturn() {
        if state.homeMemberName == nil && !state.actingAsChild { return }
        state.pinMode = "return"
        state.pinError = nil
        state.cabinetError = nil
    }

    func cancelPin() {
        pendingEnterMemberId = nil
        state.pinMode = nil
        state.pinError = nil
        state.cabinetBusy = false
    }

    func submitPin(pin: String, confirm: String) {
        guard let mode = state.pinMode, !state.cabinetBusy else { return }
        Task {
            state.cabinetBusy = true
            state.pinError = nil
            let locale = state.locale
            if mode == "set" || mode == "enter" {
                guard let memberId = pendingEnterMemberId else {
                    state.cabinetBusy = false
                    state.pinMode = nil
                    return
                }
                let saved = await (mode == "enter"
                    ? guests.setPin(pin: pin, confirm: pin, locale: locale, currentPin: pin)
                    : guests.setPin(pin: pin, confirm: confirm, locale: locale))
                if !saved {
                    let error = guests.lastErrorKey ?? "error_unreachable"
                    if mode == "set", error == "error_pin_current_required" {
                        state.cabinetBusy = false
                        state.pinMode = "enter"
                        state.pinError = error
                    } else {
                        state.cabinetBusy = false
                        state.pinError = error
                    }
                    return
                }
                await openMemberSession(memberId, pin: pin)
                return
            }
            guard let result = await guests.returnParent(pin: pin, locale: locale) else {
                state.cabinetBusy = false
                state.pinError = guests.lastErrorKey ?? "error_unreachable"
                return
            }
            apply(result)
            state.cabinetBusy = false
            state.pinMode = nil
            state.pinError = nil
            state.tab = .today
            state.cabinetError = nil
        }
    }

    func markDone(occurrenceId: String, memberId: String) {
        if state.cabinetBusy || pendingReports.contains(occurrenceId) { return }
        let locale = state.locale
        state.cabinetBusy = true
        state.cabinetError = nil
        Task {
            let stars = await guests.completeOccurrence(occurrenceId: occurrenceId, locale: locale, memberId: memberId)
            state.cabinetBusy = false
            if let stars {
                state.cabinetError = nil
                state.starsBalance = stars
                refreshToday()
            } else {
                state.cabinetError = guests.lastErrorKey ?? "error_unreachable"
            }
        }
    }

    func openReport(_ occurrenceId: String) {
        if !state.actingAsChild || state.cabinetBusy || pendingReports.contains(occurrenceId) { return }
        state.reportTaskId = occurrenceId
        state.cabinetError = nil
    }

    func closeReport() {
        if state.cabinetBusy { return }
        state.reportTaskId = nil
        state.cabinetError = nil
    }

    func submitReport(occurrenceId: String, note: String, files: [ReportUpload]) {
        if !state.actingAsChild || pendingReports.contains(occurrenceId) { return }
        if let problem = proofSizeProblem(files) {
            if state.reportTaskId == occurrenceId { state.cabinetError = problem }
            return
        }
        let locale = state.locale
        pendingReports.insert(occurrenceId)
        state.reportTaskId = nil
        state.cabinetError = nil
        state.today = markReportPending(state.today, occurrenceId: occurrenceId)
        Task {
            let stars = await uploadAndComplete(occurrenceId, note: note, files: files, locale: locale)
            pendingReports.remove(occurrenceId)
            if let stars {
                state.cabinetError = nil
                state.starsBalance = stars
            } else {
                state.cabinetError = guests.lastErrorKey ?? "error_unreachable"
            }
            refreshToday()
        }
    }

    func buyReward(_ rewardId: String) {
        if !state.actingAsChild || state.cabinetBusy { return }
        Task {
            state.cabinetBusy = true
            state.cabinetError = nil
            let locale = state.locale
            let bought = await guests.redeemReward(rewardId: rewardId, locale: locale)
            if !bought {
                state.cabinetBusy = false
                state.cabinetError = guests.lastErrorKey ?? "error_unreachable"
                return
            }
            let stars = await guests.refreshStars(locale: locale)
            state.cabinetBusy = false
            state.starsBalance = stars ?? state.starsBalance
            refreshRewards()
        }
    }

    func openNotifications() {
        state.tab = .notifications
        state.overlay = .none
        if state.role == .adult { refreshReview() }
    }

    func openSearch() {
        state.tab = .search
        state.overlay = .none
        state.searchQuery = ""
    }

    func openProfile() {
        state.tab = .profile
        state.overlay = .none
    }

    func closeOverlay() {
        let keep = state.authBusy
        state.overlay = .none
        if !keep {
            state.authError = nil
            state.authCodeSent = false
            state.authNeedsName = false
            state.authEmail = ""
        }
    }

    func sendLoginCode(_ email: String) {
        if state.authBusy { return }
        let cleaned = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let domain = cleaned.split(separator: "@").dropFirst().first.map(String.init) ?? ""
        if !cleaned.contains("@") || domain.isEmpty || !domain.contains(".") {
            state.authError = "error_validation"
            state.authEmail = cleaned
            return
        }
        let locale = state.locale
        state.authBusy = true
        state.authError = nil
        state.authEmail = cleaned
        state.authNeedsName = false
        Task {
            let ok = await guests.requestCode(email: cleaned, locale: locale)
            state.authBusy = false
            if ok {
                state.authError = nil
                state.authCodeSent = true
                state.authEmail = cleaned
            } else {
                state.authError = guests.lastErrorKey ?? "error_unreachable"
            }
        }
    }

    func confirmLogin(code: String, name: String) {
        if state.authBusy { return }
        let email = state.authEmail
        let digits = code.trimmingCharacters(in: .whitespacesAndNewlines)
        if digits.count != 4 || email.isEmpty {
            state.authError = "error_validation"
            return
        }
        if state.authNeedsName && name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            state.authError = "error_display_name_required"
            return
        }
        let locale = state.locale
        state.authBusy = true
        state.authError = nil
        Task {
            if let result = await guests.verifyLogin(email: email, code: digits, name: name, locale: locale) {
                apply(result)
                state.authBusy = false
                state.authError = nil
                state.authCodeSent = false
                state.authNeedsName = false
                state.authEmail = ""
            } else {
                let key = guests.lastErrorKey ?? "error_unreachable"
                state.authBusy = false
                state.authError = key
                state.authNeedsName = key == "error_display_name_required" || state.authNeedsName
            }
        }
    }

    func resetLogin() {
        if state.authBusy { return }
        state.authEmail = ""
        state.authError = nil
        state.authCodeSent = false
        state.authNeedsName = false
    }

    func setSearchQuery(_ value: String) { state.searchQuery = value }

    func openRewardEditor(_ id: String) {
        state.rewardEditor = id
        state.rewardError = nil
    }

    func closeRewardEditor() {
        state.rewardEditor = nil
        state.rewardBusy = false
        state.rewardError = nil
    }

    func openRewardArchive() {
        state.rewardArchive = true
        state.rewardHistoryReady = false
        refreshRewards()
    }

    func closeRewardArchive() { state.rewardArchive = false }

    func selectRewardBuyer(_ memberId: String?) { state.rewardBuyerId = memberId }

    func selectRewardPeriod(_ period: String) { state.rewardPeriod = period }

    func saveReward(_ input: RewardFormInput) {
        if state.rewardBusy { return }
        let locale = state.locale
        let existing = state.rewardEditor == "new" ? nil : state.rewardEditor
        state.rewardBusy = true
        state.rewardError = nil
        Task {
            guard let id = await guests.saveReward(
                rewardId: existing,
                title: input.title,
                description: input.description,
                starCost: input.starCost,
                stock: input.stock,
                perMemberLimit: input.perMemberLimit,
                locale: locale
            ) else {
                state.rewardBusy = false
                state.rewardError = guests.lastErrorKey ?? "error_unreachable"
                return
            }
            for photo in input.photos where !photo.data.isEmpty {
                _ = await guests.uploadRewardPhoto(
                    rewardId: id,
                    bytes: photo.data,
                    fileName: photo.name,
                    contentType: photo.mime,
                    locale: locale
                )
            }
            state.rewardBusy = false
            state.rewardEditor = nil
            refreshRewards()
        }
    }

    func removeRewardPhoto(photoId: String) {
        guard let rewardId = state.rewardEditor, rewardId != "new" else { return }
        let locale = state.locale
        Task {
            _ = await guests.deleteRewardPhoto(rewardId: rewardId, photoId: photoId, locale: locale)
            refreshRewards()
        }
    }

    func deleteReward(_ rewardId: String) {
        let locale = state.locale
        Task {
            let ok = await guests.deactivateReward(rewardId: rewardId, locale: locale)
            if !ok { state.rewardError = guests.lastErrorKey ?? "error_unreachable" }
            refreshRewards()
        }
    }

    func redeemForMember(rewardId: String, memberId: String) {
        let locale = state.locale
        Task {
            state.rewardBusy = true
            let ok = await guests.redeemReward(rewardId: rewardId, locale: locale, memberId: memberId)
            state.rewardBusy = false
            if !ok { state.rewardError = guests.lastErrorKey ?? "error_unreachable" }
            refreshRewards()
            refreshMembers()
        }
    }

    func openTimezone() { state.overlay = .timezone }
    func openLanguage() { state.overlay = .language }

    func selectLocale(_ code: String) {
        guard AppLocale.supported.contains(code) else { return }
        store.saveLocale(code)
        state.locale = code
        state.phrases = Phrases(locale: code, packs: packs)
        state.overlay = .none
        Task { await pull(code) }
    }

    func selectZone(_ zoneId: String?) {
        store.saveZone(zoneId)
        state.timeZoneId = zoneId
        state.overlay = .none
        refreshReview()
    }

    func openCreateFamily() {
        state.creatingFamily = true
        state.wizardError = nil
        state.savingFamily = false
    }

    func closeCreateFamily() {
        state.creatingFamily = false
        state.savingFamily = false
        state.wizardError = nil
    }

    func openAddMember() {
        state.addingMember = true
        state.savingMember = false
        state.memberError = nil
    }

    func closeAddMember() {
        state.addingMember = false
        state.savingMember = false
        state.memberError = nil
    }

    func addMember(isChild: Bool, name: String, kinship: String, kinshipCustom: String?, gender: String?, age: Int?) {
        if state.savingMember { return }
        let locale = state.locale
        state.savingMember = true
        state.memberError = nil
        Task {
            if let result = await guests.addMember(
                isChild: isChild,
                name: name,
                kinship: kinship,
                kinshipCustom: kinshipCustom,
                gender: gender,
                age: age,
                locale: locale
            ) {
                apply(result)
                state.savingMember = false
                state.memberError = nil
                state.addingMember = false
                state.needsFamily = false
            } else {
                state.savingMember = false
                state.memberError = guests.lastErrorKey ?? "error_unreachable"
            }
        }
    }

    func openMember(_ memberId: String) {
        if state.role != .adult { return }
        state.tab = .family
        state.profileMemberId = memberId
        state.profilePeriod = "today"
        state.memberProfile = nil
        state.inviteMemberId = nil
        state.overlay = .none
        loadMemberProfile()
    }

    func closeMember() {
        state.profileMemberId = nil
        state.memberProfile = nil
        state.inviteMemberId = nil
        refreshMembers()
    }

    func selectProfilePeriod(_ period: String) {
        guard ["today", "archive", "future"].contains(period) else { return }
        if state.profileMemberId == nil || state.profilePeriod == period { return }
        state.profilePeriod = period
        state.memberProfile = nil
        loadMemberProfile()
    }

    func openInvite(_ memberId: String) {
        if memberId == state.viewerMemberId { return }
        state.inviteMemberId = memberId
    }

    func closeInvite() { state.inviteMemberId = nil }

    func openAddTask(_ memberId: String? = nil) {
        if state.role != .adult { return }
        state.addingTask = true
        state.taskSession += 1
        state.taskPreselect = memberId
        state.savingTask = false
        state.taskError = nil
        state.inviteMemberId = nil
    }

    func closeAddTask() {
        state.addingTask = false
        state.savingTask = false
        state.taskError = nil
    }

    func createTask(_ draft: TaskDraft) {
        if state.savingTask { return }
        if let problem = validateTask(draft).first() {
            state.taskError = problem
            return
        }
        let locale = state.locale
        let body = taskBody(draft: draft, members: state.members)
        state.savingTask = true
        state.taskError = nil
        Task {
            let ok = await guests.createTask(body: body, locale: locale)
            if !ok {
                state.savingTask = false
                state.taskError = guests.lastErrorKey ?? "error_unreachable"
                return
            }
            let items = await guests.today(locale: locale)
            state.savingTask = false
            state.taskError = nil
            state.addingTask = false
            state.today = overlayPending(items ?? state.today)
        }
    }

    func inviteQr(_ token: String) async -> Data? { await guests.inviteQr(token: token) }

    func proofBytes(_ path: String) async -> Data? { await guests.proofBytes(path: path) }

    func openReview() {
        if state.role != .adult { return }
        state.reviewOpen = true
        state.reviewFocus = nil
        state.reviewFixing = false
        state.reviewError = nil
        refreshReview()
    }

    func closeReview() {
        state.reviewOpen = false
        state.reviewFocus = nil
        state.reviewFixing = false
        state.reviewError = nil
        state.reviewNoticeStars = nil
    }

    func openReviewItem(_ row: ReviewRow) {
        state.tab = .review
        state.reviewOpen = false
        state.overlay = .none
        state.reviewFocus = row.id
        state.reviewFixing = false
        state.reviewError = nil
        state.reviewNoticeStars = nil
    }

    func closeReviewItem() {
        state.reviewFocus = nil
        state.reviewFixing = false
        state.reviewError = nil
    }

    func startReviewFix() {
        state.reviewFixing = true
        state.reviewError = nil
    }

    func cancelReviewFix() {
        state.reviewFixing = false
        state.reviewError = nil
    }

    func acceptReview(_ row: ReviewRow) {
        if state.savingReview { return }
        let locale = state.locale
        state.savingReview = true
        state.reviewError = nil
        Task {
            let ok = await guests.approveReview(occurrenceId: row.occurrenceId, memberId: row.memberId, locale: locale)
            if !ok {
                state.savingReview = false
                state.reviewError = guests.lastErrorKey ?? "error_unreachable"
                return
            }
            await reloadAfterReview(locale: locale, noticeStars: row.stars)
        }
    }

    func returnReview(_ row: ReviewRow, note: String) {
        if state.savingReview { return }
        let locale = state.locale
        state.savingReview = true
        state.reviewError = nil
        Task {
            let ok = await guests.returnReview(occurrenceId: row.occurrenceId, memberId: row.memberId, note: note, locale: locale)
            if !ok {
                state.savingReview = false
                state.reviewError = guests.lastErrorKey ?? "error_unreachable"
                return
            }
            await reloadAfterReview(locale: locale, noticeStars: nil)
        }
    }

    private func openMemberSession(_ memberId: String, pin: String?) async {
        let asking = state.pinMode != nil
        state.cabinetBusy = true
        state.pinError = nil
        let locale = state.locale
        let result = await guests.enterMember(memberId: memberId, pin: pin, locale: locale)
        if result == nil, guests.lastErrorKey == "error_pin_required" {
            pendingEnterMemberId = memberId
            state.cabinetBusy = false
            state.pinMode = "set"
            state.pinError = "error_pin_required"
            return
        }
        guard let result else {
            let error = guests.lastErrorKey ?? "error_unreachable"
            state.cabinetBusy = false
            state.pinError = asking ? error : nil
            state.cabinetError = asking ? nil : error
            return
        }
        pendingEnterMemberId = nil
        apply(result)
        state.cabinetBusy = false
        state.pinMode = nil
        state.pinError = nil
        state.hasPin = true
        state.profileMemberId = nil
        state.memberProfile = nil
        state.inviteMemberId = nil
        if result.actingAsChild { state.tab = .today }
    }

    private func restoreGuest() async {
        let locale = state.locale
        let restored = await guests.restore(locale: locale)
        if let role = restored?.role {
            store.saveRole(role)
            apply(restored!)
        } else if let local = store.savedRole() {
            if let chosen = await guests.chooseRole(local, locale: locale) {
                apply(chosen)
            } else if var restored {
                restored.role = local
                apply(restored)
            }
        }
        state.sessionReady = true
    }

    private func apply(_ result: GuestSessionResult) {
        if let role = result.role { store.saveRole(role) }
        let acting = result.actingAsChild
        state.role = result.role ?? state.role
        state.needsFamily = result.needsFamily
        state.familyName = result.familyName ?? state.familyName
        state.members = result.members
        state.viewerKinship = result.viewerKinship ?? state.viewerKinship
        state.viewerName = result.viewerName ?? state.viewerName
        state.viewerMemberId = result.viewerMemberId ?? state.viewerMemberId
        state.signedIn = result.signedIn
        state.accountEmail = result.signedIn ? result.email : nil
        state.rememberedEmail = result.email ?? state.rememberedEmail
        state.actingAsChild = acting
        state.homeMemberName = result.homeMemberName
        state.starsBalance = result.starsBalance
        state.hasPin = result.hasPin
        if acting && state.tab != .rewards { state.tab = .today }
        if result.needsFamily == false {
            refreshToday()
            if (result.role ?? state.role) != .child { refreshReview() }
        }
    }

    private func pullAll() async {
        for code in AppLocale.supported { await pull(code) }
        state.phrases = Phrases(locale: state.locale, packs: packs)
    }

    private func pull(_ locale: String) async {
        switch await fetchCatalog(baseURL: guests.baseURL, locale: locale, etag: store.etag(locale)) {
        case .fresh(let strings, let etag):
            packs[locale] = strings
            store.saveCache(locale, strings: strings, etag: etag)
            if locale == state.locale { state.phrases = Phrases(locale: locale, packs: packs) }
        case .notModified, nil:
            break
        }
    }

    private func refreshToday() {
        let locale = state.locale
        todayFetch += 1
        let ticket = todayFetch
        Task {
            guard let items = await guests.today(locale: locale) else { return }
            if ticket != todayFetch { return }
            state.today = overlayPending(items)
        }
    }

    private func refreshReview() {
        let locale = state.locale
        let zone = selectedZone()
        Task {
            guard let items = await guests.review(locale: locale, zone: zone) else { return }
            state.review = items
            if let focus = state.reviewFocus, !items.contains(where: { $0.id == focus }) {
                state.reviewFocus = nil
            }
        }
    }

    private func refreshRewards() {
        let locale = state.locale
        let archive = state.rewardArchive
        Task {
            guard let items = await guests.rewards(locale: locale) else { return }
            state.rewards = items
            if archive {
                state.rewardHistory = await guests.rewards(locale: locale, includeInactive: true) ?? []
                state.rewardHistoryReady = true
            }
        }
    }

    private func refreshMembers() {
        let locale = state.locale
        Task {
            guard let session = await guests.reload(locale: locale) else { return }
            if session.actingAsChild != state.actingAsChild { return }
            if let profile = state.memberProfile {
                state.members = session.members.map { row in
                    var copy = row
                    if row.id == profile.member.id { copy.stars = profile.member.stars }
                    return copy
                }
            } else {
                state.members = session.members
            }
            state.starsBalance = session.starsBalance
            state.familyName = session.familyName ?? state.familyName
        }
    }

    private func loadMemberProfile() {
        guard let id = state.profileMemberId else { return }
        let period = state.profilePeriod
        let locale = state.locale
        let request = period == "archive" ? "past" : period
        Task {
            let raw = await guests.memberProfile(memberId: id, period: request, locale: locale)
            if state.profileMemberId != id || state.profilePeriod != period { return }
            let parsed = raw.flatMap(parseMemberProfile)
            if let parsed {
                state.members = state.members.map { row in
                    var copy = row
                    if row.id == parsed.member.id { copy.stars = parsed.member.stars }
                    return copy
                }
            }
            state.memberProfile = parsed
        }
    }

    private func reloadAfterReview(locale: String, noticeStars: Int?) async {
        let rows = await guests.review(locale: locale, zone: selectedZone()) ?? state.review
        let today = await guests.today(locale: locale)
        state.savingReview = false
        state.reviewError = nil
        state.review = rows
        if let today { state.today = overlayPending(today) }
        if let focus = state.reviewFocus, !rows.contains(where: { $0.id == focus }) { state.reviewFocus = nil }
        state.reviewFixing = false
        state.reviewNoticeStars = noticeStars
        refreshMembers()
    }

    private func selectedZone() -> TimeZone {
        if let id = state.timeZoneId, let zone = TimeZone(identifier: id) { return zone }
        return .current
    }

    private func markReportPending(_ items: [TodayTask], occurrenceId: String) -> [TodayTask] {
        items.map { row in
            guard row.id == occurrenceId else { return row }
            var copy = row
            copy.status = row.needsReview ? "pending_review" : "completed"
            return copy
        }
    }

    private func overlayPending(_ items: [TodayTask]) -> [TodayTask] {
        if pendingReports.isEmpty { return items }
        return items.map { row in
            guard pendingReports.contains(row.id) else { return row }
            var copy = row
            copy.status = row.needsReview ? "pending_review" : "completed"
            return copy
        }
    }

    private func proofSizeProblem(_ files: [ReportUpload]) -> String? {
        for file in files {
            let limit = file.kind == "video" ? 25 * 1024 * 1024 : 8 * 1024 * 1024
            if file.data.count > limit { return "error_proof_too_large" }
        }
        return nil
    }

    private func uploadAndComplete(_ occurrenceId: String, note: String, files: [ReportUpload], locale: String) async -> Int? {
        for file in files {
            let ok = await guests.uploadProof(
                occurrenceId: occurrenceId,
                bytes: file.data,
                fileName: file.name,
                contentType: file.mime,
                locale: locale
            )
            if !ok { return nil }
        }
        return await guests.completeOccurrence(occurrenceId: occurrenceId, locale: locale, note: note)
    }
}
