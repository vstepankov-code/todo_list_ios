import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

private let primaryKin = ["mom", "dad", "grandma", "grandpa"]
private let extraKin = ["great_grandma", "great_grandpa", "nanny", "tutor", "other"]

struct FamilyWizardView: View {
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme
    @State private var step = 0
    @State private var chip = ""
    @State private var extra = "nanny"
    @State private var custom = ""
    @State private var founder = ""
    @State private var family = ""
    @State private var localError: String?

    var body: some View {
        let phrases = shell.state.phrases
        let palette = colliePalette(scheme)
        let errorKey = localError ?? shell.state.wizardError
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Button(phrases.t("wizard_close")) { shell.closeCreateFamily() }
                    .foregroundStyle(palette.muted)
                Text(phrases.t("wizard_step", ["current": "\(step + 1)", "total": "2"]))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.muted)
                Text(phrases.t(step == 0 ? "family_who_you" : "family_create_title"))
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(palette.ink)
                Text(phrases.t("family_create_hint")).foregroundStyle(palette.muted)
                if step == 0 {
                    chipRow((primaryKin + ["more"]), selected: chip) { chip = $0 }
                    if chip == "more" {
                        chipRow(extraKin, selected: extra) { extra = $0 }
                        if extra == "other" {
                            field(phrases.t("kinship_custom_label"), text: $custom)
                        }
                    }
                } else {
                    field(phrases.t("family_founder_name"), text: $founder)
                    field(phrases.t("family_name"), text: $family)
                }
                if let errorKey { Text(phrases.t(errorKey)).foregroundStyle(.red) }
                HStack {
                    Button(phrases.t(step == 0 ? "action_cancel" : "wizard_back")) {
                        if step == 0 { shell.closeCreateFamily() } else { step = 0; localError = nil }
                    }
                    .frame(maxWidth: .infinity)
                    PrimaryButton(title: phrases.t(step == 0 ? "wizard_next" : "family_create"), enabled: !shell.state.savingFamily) {
                        advance(phrases: phrases)
                    }
                }
            }
            .padding(24)
        }
        .background(palette.paper)
    }

    private func advance(phrases: Phrases) {
        let kinship = chip == "more" ? extra : chip
        if step == 0 {
            if kinship.isEmpty { localError = "member_need_kinship" } else { localError = nil; step = 1 }
            return
        }
        if founder.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            localError = "member_need_name"
        } else if family.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            localError = "error_family_name_required"
        } else {
            localError = nil
            shell.createFamily(
                founderName: founder.trimmingCharacters(in: .whitespacesAndNewlines),
                familyName: family.trimmingCharacters(in: .whitespacesAndNewlines),
                kinship: kinship,
                kinshipCustom: kinship == "other" ? custom.trimmingCharacters(in: .whitespacesAndNewlines) : nil
            )
        }
    }

    private func chipRow(_ keys: [String], selected: String, onSelect: @escaping (String) -> Void) -> some View {
        let phrases = shell.state.phrases
        return FlowChips(keys.map { key in
            (key, phrases.t(key == "more" ? "kinship_more" : "kinship_\(key)"))
        }, selected: selected, onSelect: onSelect)
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 15, weight: .semibold))
            TextField(title, text: text).textFieldStyle(.roundedBorder)
        }
    }
}

struct AddMemberView: View {
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme
    @State private var isChild = true
    @State private var name = ""
    @State private var kinship = "mom"
    @State private var custom = ""
    @State private var gender = ""
    @State private var age = ""
    @State private var localError: String?

    var body: some View {
        let phrases = shell.state.phrases
        let palette = colliePalette(scheme)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Button(phrases.t("wizard_close")) { shell.closeAddMember() }.foregroundStyle(palette.muted)
                Text(phrases.t("family_add_title")).font(.system(size: 32, weight: .bold))
                Picker("", selection: $isChild) {
                    Text(phrases.t("member_child")).tag(true)
                    Text(phrases.t("member_adult")).tag(false)
                }
                .pickerStyle(.segmented)
                field(phrases.t("member_name"), text: $name)
                if isChild {
                    FlowChips([("boy", phrases.t("member_boy")), ("girl", phrases.t("member_girl"))], selected: gender) { gender = $0 }
                    field(phrases.t("member_age"), text: $age)
                } else {
                    FlowChips((primaryKin + extraKin).map { ($0, phrases.t("kinship_\($0)")) }, selected: kinship) { kinship = $0 }
                    if kinship == "other" { field(phrases.t("kinship_custom_label"), text: $custom) }
                }
                if let error = localError ?? shell.state.memberError { Text(phrases.t(error)).foregroundStyle(.red) }
                PrimaryButton(title: phrases.t("family_add_member"), enabled: !shell.state.savingMember) {
                    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    if trimmed.isEmpty {
                        localError = "member_need_name"
                        return
                    }
                    if isChild {
                        guard gender == "boy" || gender == "girl" else {
                            localError = "member_need_gender"
                            return
                        }
                        guard let years = Int(age), (0...120).contains(years) else {
                            localError = "member_need_age"
                            return
                        }
                        localError = nil
                        shell.addMember(isChild: true, name: trimmed, kinship: "other", kinshipCustom: nil, gender: gender, age: years)
                    } else {
                        if kinship.isEmpty {
                            localError = "member_need_kinship"
                            return
                        }
                        localError = nil
                        shell.addMember(
                            isChild: false,
                            name: trimmed,
                            kinship: kinship,
                            kinshipCustom: kinship == "other" ? custom.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
                            gender: nil,
                            age: nil
                        )
                    }
                }
            }
            .padding(24)
        }
        .background(palette.paper)
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 15, weight: .semibold))
            TextField(title, text: text).textFieldStyle(.roundedBorder)
        }
    }
}

struct TaskWizardView: View {
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme
    @State private var draft = TaskDraft()
    @State private var step = 0
    @State private var ready = false

    var body: some View {
        let phrases = shell.state.phrases
        let palette = colliePalette(scheme)
        let steps = taskWizardSteps(assigneeCount: draft.memberIds.count)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Button(phrases.t("wizard_close")) { shell.closeAddTask() }.foregroundStyle(palette.muted)
                Text(phrases.t("wizard_step", ["current": "\((steps.firstIndex(of: step) ?? 0) + 1)", "total": "\(steps.count)"]))
                    .foregroundStyle(palette.muted)
                stepBody(phrases: phrases)
                if let error = shell.state.taskError { Text(phrases.t(error)).foregroundStyle(.red) }
                HStack {
                    Button(phrases.t("wizard_back")) {
                        let next = moveTaskWizardStep(step: step, assigneeCount: draft.memberIds.count, forward: false)
                        if next == step { shell.closeAddTask() } else { step = next }
                    }
                    .frame(maxWidth: .infinity)
                    PrimaryButton(title: phrases.t(step == steps.last ? "task_create" : "wizard_next"), enabled: !shell.state.savingTask) {
                        if step == steps.last {
                            shell.createTask(draft)
                        } else if let problem = validateTask(draft).forStep(step) {
                            shell.state.taskError = problem
                        } else {
                            shell.state.taskError = nil
                            step = moveTaskWizardStep(step: step, assigneeCount: draft.memberIds.count, forward: true)
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(palette.paper)
        .onAppear {
            if !ready {
                draft = defaultTaskDraft(members: shell.state.members, preselectId: shell.state.taskPreselect)
                ready = true
            }
        }
    }

    @ViewBuilder private func stepBody(phrases: Phrases) -> some View {
        switch step {
        case 0:
            Text(phrases.t("task_title")).font(.system(size: 28, weight: .bold))
            TextField(phrases.t("task_title"), text: $draft.title).textFieldStyle(.roundedBorder)
            TextField(phrases.t("task_instruction"), text: $draft.instruction, axis: .vertical).textFieldStyle(.roundedBorder)
            TaskGlyph(key: draft.iconSource == "manual" ? draft.iconKey : suggestTaskIcon(draft.title), title: draft.title)
        case 1:
            Text(phrases.t("task_assignees")).font(.system(size: 28, weight: .bold))
            if showAllChildren(shell.state.members) {
                toggle(phrases.t("task_all_children"), on: assigneeScope(members: shell.state.members, selectedIds: draft.memberIds) == "all_children") {
                    draft.memberIds = toggleGroup(members: shell.state.members, selectedIds: draft.memberIds, child: true)
                }
            }
            if showAllAdults(shell.state.members) {
                toggle(phrases.t("task_all_adults"), on: assigneeScope(members: shell.state.members, selectedIds: draft.memberIds) == "all_adults") {
                    draft.memberIds = toggleGroup(members: shell.state.members, selectedIds: draft.memberIds, child: false)
                }
            }
            ForEach(shell.state.members, id: \.id) { member in
                toggle(member.displayName, on: draft.memberIds.contains(member.id)) {
                    draft.memberIds = toggleMember(members: shell.state.members, selectedIds: draft.memberIds, id: member.id)
                }
            }
        case 2:
            Text(phrases.t("task_schedule")).font(.system(size: 28, weight: .bold))
            ForEach(["today", "date", "range", "recurring", "none"], id: \.self) { kind in
                toggle(phrases.t(scheduleKey(kind)), on: draft.scheduleType == kind) { draft.scheduleType = kind }
            }
            if draft.scheduleType == "date" { TextField("YYYY-MM-DD", text: $draft.dueDate).textFieldStyle(.roundedBorder) }
            if draft.scheduleType == "range" {
                TextField(phrases.t("task_start_date"), text: $draft.startDate).textFieldStyle(.roundedBorder)
                TextField(phrases.t("task_end_date"), text: $draft.endDate).textFieldStyle(.roundedBorder)
                toggle(phrases.t("task_daily_checkin"), on: draft.dailyCheckIn) { draft.dailyCheckIn.toggle() }
            }
            if draft.scheduleType == "recurring" {
                ForEach(["daily", "weekly", "selected_days"], id: \.self) { kind in
                    toggle(phrases.t(kind == "daily" ? "task_repeat_daily" : kind == "weekly" ? "task_repeat_weekly" : "task_repeat_days"), on: draft.recurrenceKind == kind) {
                        draft.recurrenceKind = kind
                    }
                }
            }
            TextField(phrases.t("task_time"), text: $draft.dueTime).textFieldStyle(.roundedBorder)
        case 3:
            Text(phrases.t("task_collective")).font(.system(size: 28, weight: .bold))
            toggle(phrases.t("task_collective"), on: draft.collective) { draft.collective.toggle() }
        case 4:
            Text(phrases.t("task_proof")).font(.system(size: 28, weight: .bold))
            ForEach(["mark", "photo", "video", "text"], id: \.self) { kind in
                toggle(phrases.t(proofName(kind)), on: draft.proofKinds.contains(kind)) {
                    draft.proofKinds = toggleProof(kinds: draft.proofKinds, kind: kind)
                }
            }
            toggle(phrases.t("task_needs_review"), on: draft.needsReview) { draft.needsReview.toggle() }
        case 5:
            Text(phrases.t("task_stars")).font(.system(size: 28, weight: .bold))
            Stepper(value: $draft.stars, in: 0...100) { Text("\(draft.stars)") }
        default:
            Text(phrases.t("task_preview")).font(.system(size: 28, weight: .bold))
            Text(draft.title).font(.system(size: 20, weight: .semibold))
            Text(assigneeSummary(members: shell.state.members, selectedIds: draft.memberIds, phrases: phrases, locale: shell.state.locale))
            Text(scheduleSummary(draft: draft, phrases: phrases))
            Text(proofSummary(draft: draft, phrases: phrases))
        }
    }

    private func toggle(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(colliePalette(scheme).ink)
                Spacer()
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(colliePalette(scheme).green)
            }
        }
        .buttonStyle(.plain)
    }

    private func scheduleKey(_ kind: String) -> String {
        switch kind {
        case "none": return "task_due_none"
        case "date": return "task_due_date"
        case "range": return "task_due_range"
        case "recurring": return "task_due_recurring"
        default: return "task_due_today"
        }
    }

    private func proofName(_ kind: String) -> String {
        switch kind {
        case "photo": return "task_proof_photo"
        case "video": return "task_proof_video"
        case "text": return "task_proof_text"
        default: return "task_proof_mark"
        }
    }
}

struct ReportWizardView: View {
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme
    @State private var note = ""
    @State private var files: [ReportUpload] = []
    @State private var picker: PhotosPickerItem?

    var body: some View {
        let phrases = shell.state.phrases
        let task = shell.state.today.first { $0.id == shell.state.reportTaskId }
        let steps = reportWizardSteps(proofType: task?.proofType ?? "mark")
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Button(phrases.t("wizard_close")) { shell.closeReport() }.foregroundStyle(colliePalette(scheme).muted)
                Text(task?.title ?? phrases.t("task_mark_done")).font(.system(size: 32, weight: .bold))
                if steps.contains("text") || steps.contains("summary") {
                    TextField(phrases.t("task_proof_text"), text: $note, axis: .vertical).textFieldStyle(.roundedBorder)
                }
                if steps.contains("photo") || steps.contains("media") {
                    PhotosPicker(selection: $picker, matching: .images) { Text(phrases.t("task_proof_photo")) }
                }
                if steps.contains("video") || steps.contains("media") {
                    PhotosPicker(selection: $picker, matching: .videos) { Text(phrases.t("task_proof_video")) }
                }
                ForEach(files) { file in Text(file.name).foregroundStyle(colliePalette(scheme).muted) }
                if let error = shell.state.cabinetError { Text(phrases.t(error)).foregroundStyle(.red) }
                PrimaryButton(title: phrases.t("task_mark_done")) {
                    guard let id = shell.state.reportTaskId else { return }
                    shell.submitReport(occurrenceId: id, note: note, files: files)
                }
            }
            .padding(24)
        }
        .background(colliePalette(scheme).paper)
        .onChange(of: picker) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    let video = item.supportedContentTypes.contains { $0.conforms(to: .movie) }
                    files.append(ReportUpload(
                        uri: UUID().uuidString,
                        name: video ? "video.mp4" : "photo.jpg",
                        mime: video ? "video/mp4" : "image/jpeg",
                        kind: video ? "video" : "photo",
                        data: data
                    ))
                }
            }
        }
    }
}

struct RewardFormView: View {
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme
    @State private var title = ""
    @State private var about = ""
    @State private var stars = 5
    @State private var stockLimited = false
    @State private var stockCount = 1
    @State private var oneEach = false
    @State private var photos: [ReportUpload] = []
    @State private var picker: PhotosPickerItem?

    var body: some View {
        let phrases = shell.state.phrases
        let existing = shell.state.rewards.first { $0.id == shell.state.rewardEditor }
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Button(phrases.t("wizard_close")) { shell.closeRewardEditor() }.foregroundStyle(colliePalette(scheme).muted)
                Text(phrases.t(existing == nil ? "rewards_add" : "rewards_edit")).font(.system(size: 32, weight: .bold))
                TextField(phrases.t("rewards_name"), text: $title).textFieldStyle(.roundedBorder)
                TextField(phrases.t("rewards_description"), text: $about, axis: .vertical).textFieldStyle(.roundedBorder)
                Stepper(phrases.t("family_stars", ["count": String(stars)]), value: $stars, in: 1...999)
                Toggle(isOn: $stockLimited) {
                    Text(phrases.t("rewards_stock_limited"))
                }
                .tint(colliePalette(scheme).green)
                if stockLimited {
                    Stepper(value: $stockCount, in: 1...100000) {
                        HStack {
                            Text(phrases.t("rewards_stock"))
                            Spacer()
                            Text("\(stockCount)")
                        }
                    }
                }
                Toggle(isOn: $oneEach) {
                    Text(phrases.t("rewards_one_each"))
                }
                .tint(colliePalette(scheme).green)
                PhotosPicker(selection: $picker, matching: .images) { Text(phrases.t("rewards_photo_add")) }
                if let error = shell.state.rewardError { Text(phrases.t(error)).foregroundStyle(.red) }
                PrimaryButton(title: phrases.t("action_save"), enabled: !shell.state.rewardBusy) {
                    shell.saveReward(RewardFormInput(
                        title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                        description: about.trimmingCharacters(in: .whitespacesAndNewlines),
                        starCost: stars,
                        stock: stockLimited ? stockCount : nil,
                        perMemberLimit: oneEach ? 1 : nil,
                        photos: photos
                    ))
                }
            }
            .padding(24)
        }
        .background(colliePalette(scheme).paper)
        .onAppear {
            if let existing {
                title = existing.title
                about = existing.description ?? ""
                stars = existing.stars
                if let count = existing.stock, count > 0 {
                    stockLimited = true
                    stockCount = count
                } else {
                    stockLimited = false
                    stockCount = 1
                }
                oneEach = (existing.perMemberLimit ?? 0) > 0
            }
        }
        .onChange(of: picker) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    photos.append(ReportUpload(uri: UUID().uuidString, name: "reward.jpg", mime: "image/jpeg", kind: "photo", data: data))
                }
            }
        }
    }
}

struct FlowChips: View {
    var items: [(String, String)]
    var selected: String
    var onSelect: (String) -> Void
    @Environment(\.colorScheme) private var scheme

    init(_ items: [(String, String)], selected: String, onSelect: @escaping (String) -> Void) {
        self.items = items
        self.selected = selected
        self.onSelect = onSelect
    }

    var body: some View {
        let palette = colliePalette(scheme)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
            ForEach(items, id: \.0) { item in
                Button(item.1) { onSelect(item.0) }
                    .font(.system(size: 15, weight: .semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(selected == item.0 ? palette.onGreen : palette.ink)
                    .background(selected == item.0 ? palette.green : palette.card, in: Capsule())
            }
        }
    }
}
