import BeaverDesignSystem
import SwiftUI

/// 피그마 `Search Field`입니다. 글자를 넣으면 오른쪽에 지우기 버튼이 나옵니다.
struct HomeSearchField: View {
    @Binding var text: String
    var onSubmit: () -> Void

    var body: some View {
        HStack(spacing: BeaverUI.Spacing._8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(HomePalette.textSecondary)
                .accessibilityHidden(true)
            TextField(text: $text) {
                Text("가고싶은 부스를 입력하세요").foregroundStyle(HomePalette.textMuted)
            }
            .beaverTypography(.body2)
            .foregroundStyle(HomePalette.textPrimary)
            .tint(HomePalette.primaryLight)
            .submitLabel(.search)
            .onSubmit(onSubmit)
            .accessibilityIdentifier("home-search-field")

            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(HomePalette.textSecondary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("검색어 지우기")
            }
        }
        .padding(.horizontal, BeaverUI.Spacing._16)
        .frame(minHeight: 48)
        .glassEffect(.regular.tint(.black.opacity(0.45)), in: .capsule)
    }
}

/// 피그마 바텀시트의 필터 칩 줄입니다. 맨 앞은 "전체"이고, 고른 칩은 빨간색으로 보입니다.
struct HomeFilterChips<Option: Hashable & RawRepresentable<String>>: View {
    let options: [Option]
    @Binding var selection: Option?

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: BeaverUI.Spacing._8) {
                ForEach([nil] + options.map(Optional.some), id: \.self) { option in
                    let isSelected = option == selection
                    Button { selection = option } label: {
                        Text(option?.rawValue ?? "전체")
                            .beaverTypography(.caption1)
                            .foregroundStyle(.white)
                            .padding(.horizontal, BeaverUI.Spacing._12)
                            .padding(.vertical, BeaverUI.Spacing._8)
                            .background(
                                isSelected ? HomePalette.primaryLight : HomePalette.surfaceDark,
                                in: .rect(cornerRadius: 24)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.horizontal, BeaverUI.Spacing._16)
        }
        .scrollIndicators(.hidden)
    }
}

/// 피그마 `Score Chip`입니다. 빨간 바탕의 작은 알약 모양 글자로, 부스 카드의 "여기서 출발 →"에 씁니다.
struct HomeScoreChip: View {
    let text: String
    var background: Color = HomePalette.primaryLight

    var body: some View {
        Text(text)
            .beaverTypography(.caption2)
            .foregroundStyle(HomePalette.textPrimary)
            .padding(BeaverUI.Spacing._8)
            .background(background, in: .rect(cornerRadius: 12))
    }
}

/// 피그마 바텀시트의 부스 카드입니다. 게임 이미지 위에 이름, 운영 여부, 전시관·번호·장르를 겹치고
/// 오른쪽 아래에 "여기서 출발 →" 버튼을 둡니다.
///
/// 카드를 누르면 부스를 고르고, "여기서 출발"을 누르면 그 부스에서 길안내를 시작합니다.
struct HomeBoothCard: View {
    static let size = CGSize(width: 278, height: 120)

    let booth: HomeBooth
    var onSelect: () -> Void
    var onStartRoute: () -> Void

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Button(action: onSelect) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(booth.name)
                            .beaverTypography(.title2)
                            .foregroundStyle(HomePalette.textPrimary)
                            .lineLimit(1)
                        if booth.isOpen {
                            Text("운영중")
                                .beaverTypography(.caption1)
                                .foregroundStyle(HomePalette.textSecondary)
                                .fixedSize()
                        }
                    }
                    Text("\(booth.hall) · \(booth.number) · \(booth.genre)")
                        .beaverTypography(.caption1)
                        .foregroundStyle(HomePalette.textSecondary)
                        .lineLimit(1)
                }
                .padding(BeaverUI.Spacing._16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibilityLabel)

            Button(action: onStartRoute) {
                HomeScoreChip(text: "여기서 출발 →")
            }
            .buttonStyle(.plain)
            .padding(BeaverUI.Spacing._16)
            .accessibilityLabel("\(booth.name)에서 출발")
            .accessibilityIdentifier("home-booth-start-\(booth.id)")
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background { artwork }
        .clipShape(.rect(cornerRadius: 20))
    }

    private var accessibilityLabel: String {
        let parts: [String?] = [booth.name, booth.isOpen ? "운영중" : nil, booth.hall, booth.number, booth.genre]
        return parts.compactMap(\.self).joined(separator: ", ")
    }

    private var artwork: some View {
        ZStack {
            HomePalette.surfaceDark
            AsyncImage(url: booth.imageURL) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(HomePalette.textMuted)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, BeaverUI.Spacing._24)
            }
            // 글자가 놓이는 왼쪽을 더 어둡게 합니다.
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.7), location: 0),
                    .init(color: .black.opacity(0.3), location: 0.42),
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
        .accessibilityHidden(true)
    }
}

/// 피그마 바텀시트의 편의시설 한 줄입니다. 이름과 위치 설명, 필요하면 아래에 설명을 붙입니다.
struct HomeAmenityRow: View {
    let amenity: HomeAmenity
    var onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: BeaverUI.Spacing._4) {
                HStack(alignment: .firstTextBaseline, spacing: BeaverUI.Spacing._4) {
                    Text(amenity.name)
                        .beaverTypography(.body2)
                        .foregroundStyle(HomePalette.textPrimary)
                    Text(amenity.locationHint)
                        .beaverTypography(.caption2)
                        .foregroundStyle(HomePalette.textSecondary)
                }
                if let detail = amenity.detail {
                    Text(detail)
                        .beaverTypography(.caption1)
                        .foregroundStyle(HomePalette.textSecondary)
                }
            }
            .padding(.horizontal, BeaverUI.Spacing._16)
            .padding(.vertical, amenity.detail == nil ? BeaverUI.Spacing._10 : BeaverUI.Spacing._12)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(HomePalette.line))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// 지도 위 오른쪽 아래에 떠 있는 "부스 촬영하기" 버튼입니다.
struct HomeCameraButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: BeaverUI.Spacing._8) {
                Image("camera", bundle: .module)
                    .accessibilityHidden(true)
                Text("부스 촬영하기")
                    .beaverTypography(.body2)
                    .foregroundStyle(HomePalette.textPrimary)
            }
            .padding(.horizontal, BeaverUI.Spacing._16)
            .padding(.vertical, BeaverUI.Spacing._12)
            .background(HomePalette.cameraGradient, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home-camera-button")
    }
}

/// 피그마 `Comp / Tab Bar`입니다.
struct HomeTabBar: View {
    let selection: HomeTab
    var onSelect: (HomeTab) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(HomeTab.allCases) { tab in
                let isSelected = tab == selection
                Button { onSelect(tab) } label: {
                    VStack(spacing: BeaverUI.Spacing._4) {
                        icon(for: tab, isSelected: isSelected)
                            .frame(width: 28, height: 28)
                            .accessibilityHidden(true)
                        Text(tab.rawValue)
                            .beaverTypography(isSelected ? .caption2.weight(.bold) : .caption2)
                            .foregroundStyle(isSelected ? HomePalette.primaryLight : HomePalette.textPrimary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 72)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.horizontal, BeaverUI.Spacing._8)
        .background(HomePalette.background)
    }

    @ViewBuilder
    private func icon(for tab: HomeTab, isSelected: Bool) -> some View {
        switch tab {
        case .map:
            if isSelected {
                Image("map-fill", bundle: .module)
            } else {
                Image(systemName: "map").font(.system(size: 22)).foregroundStyle(HomePalette.textPrimary)
            }
        case .review: Image("pen-tool", bundle: .module)
        case .myRecord: Image("clipboard", bundle: .module)
        }
    }
}
