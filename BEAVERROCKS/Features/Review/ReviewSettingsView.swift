import ComposableArchitecture
import SwiftUI

struct ReviewSettingsView: View {
    @Bindable var store: StoreOf<ReviewSettingsFeature>
    @Environment(\.dismiss) private var dismiss
    @State private var confirmsDeletion = false

    var body: some View {
        NavigationStack {
            Form {
                Section("차단한 작성자") {
                    if store.blockedAuthors.isEmpty {
                        Text("차단한 작성자가 없어요.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(store.blockedAuthors) { author in
                        let name = ReviewContentFilter.maskProfanity(in: author.name)
                        HStack {
                            Text(verbatim: name)
                            Spacer()
                            Button("차단 해제") { store.send(.unblockAuthor(author.id)) }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("\(name) 차단 해제")
                        }
                    }
                }

                Section {
                    if let support = URL(string: "mailto:\(ReviewReportDraft.address)") {
                        Link("평론 운영팀에 문의", destination: support).analyticsLink(.supportEmail)
                    }
                    if let privacy = URL(string: "https://fpmaps-beaverrocks2026.github.io/beaver-ios/privacy/") {
                        Link("개인정보 처리방침", destination: privacy).analyticsLink(.privacyPolicy)
                    }
                    if let terms = ReviewCommunityRules.url {
                        Link("커뮤니티 이용 규칙", destination: terms).analyticsLink(.communityRules)
                    }
                }

                Section {
                    if store.isDeleting {
                        ProgressView("내 평론을 삭제하고 있어요")
                    } else {
                        Button("내 평론 모두 삭제", role: .destructive) { confirmsDeletion = true }
                    }
                }
            }
            .analyticsScreen(.reviewSettings)
            .navigationTitle("평론 설정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("닫기") { dismiss() }.disabled(store.isDeleting)
                }
            }
            .confirmationDialog(
                "내 평론을 모두 삭제할까요?",
                isPresented: $confirmsDeletion,
                titleVisibility: .visible
            ) {
                Button("삭제", role: .destructive) { store.send(.deleteConfirmed) }
                Button("취소", role: .cancel) {}
            } message: {
                Text("이 기기에서 관리하는 평론이 앱과 행사 모니터에서 삭제돼요. 삭제한 평론은 복구할 수 없어요.")
            }
            .alert($store.scope(state: \.notice, action: \.notice))
        }
        .interactiveDismissDisabled(store.isDeleting)
    }
}
