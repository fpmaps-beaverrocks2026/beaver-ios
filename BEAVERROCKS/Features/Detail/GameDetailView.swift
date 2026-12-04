import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

/// 부스 상세 (모달 시트). 기본 내비게이션 바(닫기·제목·공유), 대표 이미지, 소개, 태그, 통계, 평론하기, 바로가기 목록 순으로 스크롤한다.
struct GameDetailView: View {
    @Bindable var store: StoreOf<GameDetailFeature>
    /// 대표 이미지는 시트가 열린 뒤 메인 스레드 밖에서 디코딩한다 (열 때 끊기지 않게).
    @State private var art: UIImage?

    private var game: CatalogGame { store.game }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Group {
                        hero
                            .padding(.top, 8)
                        summary
                            .padding(.top, 24)
                        introduction
                            .padding(.top, 20)
                        tags
                            .padding(.top, 16)
                        if !statItems.isEmpty {
                            stats
                                .padding(.top, 24)
                        }
                        Button(store.myReview == nil ? "이 부스 평론하기" : "내 평론 고치기") {
                            store.send(.reviewButtonTapped)
                        }
                            .primaryButton()
                            .padding(.top, 24)
                    }
                    .padding(.horizontal, BeaverUI.Spacing._24)

                    links
                        .padding(.top, 12)
                }
                .padding(.bottom, 40)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(BeaverUI.ColorToken.neutralDark)
            .navigationTitle("부스 정보")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(role: .close) { store.send(.closeButtonTapped) }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: store.videoURL?.absoluteString ?? "\(game.titleKo) · 부스 \(game.booth)",
                              subject: Text(game.titleKo),
                              message: Text("\(game.titleKo) · 부스 \(game.booth)"))
                }
            }
            // 툴바 아이콘은 주요색 대신 본문 색으로.
            .tint(BeaverUI.ColorToken.neutralPrimary)
        }
        .toast(store.toastMessage)
        .sheet(item: $store.scope(state: \.reviewEditor, action: \.reviewEditor)) { editorStore in
            ReviewEditorView(store: editorStore)
        }
        .presentationDetents([.large])
        .presentationBackground(BeaverUI.ColorToken.neutralDark)
    }

    // MARK: - 대표 이미지

    /// 화면 맨 위 대표 이미지 (높이 300). 읽기 전에는 `BeaverUI.ColorPrimitive.Grayscale._900` 바탕만 보인다.
    private var hero: some View {
        BeaverUI.ColorPrimitive.Grayscale._900
            .frame(height: 300)
            .overlay {
                if let art {
                    Image(uiImage: art)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
            }
            .clipShape(.rect(cornerRadius: Theme.heroRadius))
            .accessibilityHidden(true)
            .task(id: game.art) {
                guard let path = Bundle.main.path(forResource: game.art, ofType: nil),
                      let image = await UIImage(contentsOfFile: path)?.byPreparingForDisplay()
                else { return }
                withAnimation(.easeOut(duration: 0.2)) { art = image }
            }
    }

    // MARK: - 요약

    /// 부스 번호 · 국가, 방문 배지, 게임 이름, 영문 이름 · 팀.
    private var summary: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("부스 \(game.booth) · \(game.country)")
                    .beaverTypography(.caption1.weight(.semibold))
                    .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._400)
                Spacer()
                if store.visitLog.isVisited(game) {
                    Label("방문 완료", systemImage: "checkmark")
                        .labelStyle(VisitedBadgeLabelStyle())
                        .transition(.opacity)
                }
            }
            Text(game.titleKo)
                .beaverTypography(.title1.weight(.bold))
                .foregroundStyle(.white)
                .padding(.top, 8)
            Text(game.titleEn == game.titleKo ? game.teamKo : "\(game.titleEn) · \(game.teamKo)")
                .beaverTypography(.body2.weight(.regular))
                .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._400)
        }
        .accessibilityElement(children: .combine)
    }

    /// 핵심 한 줄 + 설명. 긴 설명은 처음에 네 줄만 보여준다.
    private var introduction: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(game.coreKo)
                .beaverTypography(.body1.weight(.semibold))
                .foregroundStyle(.white)
            Text(game.descKo)
                .beaverTypography(.body2.weight(.regular))
                .foregroundStyle(BeaverUI.ColorToken.neutralPrimary.opacity(0.72))
                .lineLimit(store.showsFullDescription ? nil : 4)
            if game.descKo.count > 120 {
                Button(store.showsFullDescription ? "접기" : "더 보기") {
                    store.send(.descriptionToggleButtonTapped, animation: .snappy)
                }
                .beaverTypography(.caption1.weight(.semibold))
                .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                .frame(minHeight: Theme.touchMinimum)
            }
        }
    }

    /// 장르 · 플랫폼 · 어린이 이용 칩. 넘치면 가로로 스크롤한다.
    private var tags: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(game.genres, id: \.self) { genre in
                    ChipView(text: genre)
                }
                ChipView(text: game.platform)
                ChipView(text: game.childFriendly ? "어린이 이용 가능" : "어린이 이용 주의",
                         systemImage: "figure.and.child.holdinghands")
            }
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    // MARK: - 통계

    /// 실제 값이 있는 칸만 보여준다 (평점·예상 플레이 시간은 데이터가 생기면 추가).
    private var statItems: [(value: String, label: String)] {
        var items: [(String, String)] = []
        if let order = store.visitLog.visitOrder(of: game) {
            items.append(("\(order)번째", "방문 순서"))
        }
        if let percent = store.matchPercent {
            items.append(("\(percent)%", "간판 일치도"))
        }
        if let review = store.myReview {
            items.append(("\(review.score)점", "내 평론 · \(review.grade.title)"))
        }
        return items
    }

    /// 통계 칸들을 세로 구분선으로 나눠 한 줄에 보여준다.
    private var stats: some View {
        HStack(spacing: 0) {
            ForEach(Array(statItems.enumerated()), id: \.offset) { index, item in
                if index > 0 {
                    BeaverUI.ColorPrimitive.Grayscale._600.frame(width: 1, height: 40)
                }
                VStack(spacing: 2) {
                    Text(item.value)
                        .beaverTypography(.title2.weight(.bold))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                    Text(item.label)
                        .beaverTypography(.caption1)
                        .foregroundStyle(BeaverUI.ColorToken.neutralPrimary.opacity(0.66))
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 20)
        .background(BeaverUI.ColorPrimitive.Grayscale._700, in: .rect(cornerRadius: Theme.panelRadius))
    }

    // MARK: - 바로가기

    /// 지도에서 보기 · 게임 소개 영상 바로가기 줄.
    private var links: some View {
        VStack(spacing: 0) {
            LinkRowView(title: "지도에서 이 부스 보기", systemImage: "mappin", trailingImage: "chevron.right") {
                store.send(.showOnMapButtonTapped)
            }
            if store.videoURL != nil {
                BeaverUI.ColorPrimitive.Grayscale._800.frame(height: 1).padding(.leading, 64)
                LinkRowView(title: "게임 소개 영상", systemImage: "play.rectangle", trailingImage: "arrow.up.right") {
                    store.send(.videoButtonTapped)
                }
            }
        }
    }
}

/// 상세 화면 목록 한 줄: 아이콘 24 → 글자 → 오른쪽 화살표.
private struct LinkRowView: View {
    /// 줄 글자.
    let title: String
    /// 왼쪽 아이콘 (SF Symbol).
    let systemImage: String
    /// 오른쪽 화살표 모양. 앱 안 이동은 `chevron.right`, 바깥 링크는 `arrow.up.right`.
    let trailingImage: String
    /// 줄을 눌렀을 때.
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            HStack(spacing: 16) {
                Image(systemName: systemImage)
                    .font(.system(size: 20))
                    .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._400)
                    .frame(width: 24, height: 24)
                Text(title)
                    .beaverTypography(.body1.weight(.medium))
                    .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                Spacer()
                Image(systemName: trailingImage)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._400)
            }
            .padding(.horizontal, BeaverUI.Spacing._24)
            .padding(.vertical, 16)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// "방문 완료" 배지: 주요색 테두리 캡슐 + 체크.
private struct VisitedBadgeLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(BeaverUI.ColorToken.primaryLight)
            configuration.title
                .beaverTypography(.caption2.weight(.semibold))
                .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
        }
        .padding(.horizontal, 10)
        .frame(height: 26)
        .overlay(Capsule().strokeBorder(BeaverUI.ColorToken.primaryLight, lineWidth: 1))
    }
}

#Preview {
    GameDetailView(store: Store(initialState: GameDetailFeature.State(game: Catalog.bundled.games[0], matchPercent: 92)) {
        GameDetailFeature()
    })
    .preferredColorScheme(.dark)
}
