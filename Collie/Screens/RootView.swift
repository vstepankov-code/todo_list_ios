import SwiftUI

struct RootView: View {
    @EnvironmentObject private var shell: ShellModel

    var body: some View {
        let state = shell.state
        Group {
            if !state.sessionReady && state.role == nil {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if state.role == nil {
                RoleView()
            } else if state.creatingFamily {
                FamilyWizardView()
            } else if state.role == .adult && state.addingMember {
                AddMemberView()
            } else if state.role == .adult && state.addingTask {
                TaskWizardView()
                    .id(state.taskSession)
            } else if state.role == .adult, state.reviewFocus != nil {
                ReviewDetailView()
            } else if state.role == .adult, state.rewardEditor != nil {
                RewardFormView()
            } else if state.actingAsChild, state.reportTaskId != nil {
                ReportWizardView()
            } else if state.role == .adult && state.reviewOpen {
                ReviewQueueView()
            } else if state.actingAsChild {
                ChildHomeView()
            } else {
                HomeView()
            }
        }
        .overlay {
            if state.pinMode != nil { PinDialog() }
            if let invite = state.members.first(where: { $0.id == state.inviteMemberId }),
               invite.inviteUrl?.isEmpty == false {
                InviteSheet(member: invite)
            }
        }
    }
}

struct RoleView: View {
    @EnvironmentObject private var shell: ShellModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let phrases = shell.state.phrases
        let palette = colliePalette(scheme)
        ZStack {
            Wash()
            ScrollView {
                VStack(spacing: 12) {
                    Text("🐶")
                        .font(.system(size: 64))
                        .frame(width: 104, height: 104)
                        .background(scheme == .dark ? palette.card : palette.gold, in: Circle())
                        .padding(.top, 28)
                    Text(phrases.t("guest_role_title"))
                        .font(.system(size: 32, weight: .bold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(palette.ink)
                        .padding(.top, 16)
                    Text(phrases.t("guest_role_subtitle"))
                        .font(.system(size: 17, weight: .medium))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(palette.muted)
                    roleCard(title: phrases.t("guest_role_parent"), hint: phrases.t("guest_role_parent_hint"), filled: false) {
                        shell.selectRole(.adult)
                    }
                    .padding(.top, 24)
                    roleCard(title: phrases.t("guest_role_child"), hint: phrases.t("guest_role_child_hint"), filled: true) {
                        shell.selectRole(.child)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
    }

    private func roleCard(title: String, hint: String, filled: Bool, action: @escaping () -> Void) -> some View {
        let palette = colliePalette(scheme)
        return Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 18, weight: .semibold))
                Text(hint).font(.system(size: 15, weight: .medium))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 22)
            .padding(.vertical, 22)
            .foregroundStyle(filled ? palette.onGreen : palette.ink)
            .background(filled ? palette.green : palette.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(filled ? Color.clear : palette.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
