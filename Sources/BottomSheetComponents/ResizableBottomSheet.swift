import SwiftUI

/// 손가락을 따라 높이가 바뀌는 아래쪽 창입니다. 버튼은 내용 아래에 놓입니다.
/// 접혀 있을 때 창 위에 층 이름 같은 짧은 정보를 보여 줄 수 있습니다.
///
/// 화면에 `@State private var presentation = BottomSheetPresentation()`을 두고 창을 화면 아래에 겹쳐 놓습니다.
/// 창이 들어갈 크기와 본문, 버튼, 펼쳤을 때의 배경을 넘깁니다.
/// 아래 예제의 `visibleSize`는 화면 가장자리 여백을 빼고 실제로 쓸 수 있는 공간의 크기입니다.
///
/// ```swift
/// ResizableBottomSheet(presentation: $presentation, availableSize: visibleSize) {
///     Text("층별 시설을 둘러보세요.")
/// } actions: {
///     Button("시설 보기", action: showFacilities)
/// } expandedBackground: {
///     Color(uiColor: .systemBackground)
/// }
/// ```
public struct ResizableBottomSheet<Content: View, Actions: View, Accessory: View, ExpandedBackground: View>: View {
    @Binding private var presentation: BottomSheetPresentation
    private let availableSize: CGSize
    private let safeAreaInsets: EdgeInsets
    private let topBarHeight: CGFloat
    private let collapsedHeight: CGFloat
    private let expandedBottomPadding: CGFloat
    private let expandedTopInset: CGFloat?
    private let identifier: String
    private let onCoveredHeightChange: (CGFloat) -> Void
    private let accessory: () -> Accessory
    private let content: () -> Content
    private let actions: () -> Actions
    private let expandedBackground: () -> ExpandedBackground

    @State private var actionsHeight: CGFloat = 50
    @State private var renderedHeight: CGFloat = 0

    /// 전체 크기에는 화면 가장자리의 여백도 포함합니다.
    /// 접힌 창이 차지하는 높이를 받아 지도가 가려지지 않도록 위치를 맞출 수 있습니다.
    public init(
        presentation: Binding<BottomSheetPresentation>,
        availableSize: CGSize,
        safeAreaInsets: EdgeInsets = .init(),
        topBarHeight: CGFloat = 0,
        collapsedHeight: CGFloat = 376,
        expandedBottomPadding: CGFloat = 16,
        expandedTopInset: CGFloat? = nil,
        accessibilityIdentifier: String = "resizable-bottom-sheet",
        onCoveredHeightChange: @escaping (CGFloat) -> Void = { _ in },
        @ViewBuilder accessory: @escaping () -> Accessory = { EmptyView() },
        @ViewBuilder content: @escaping () -> Content,
        @ViewBuilder actions: @escaping () -> Actions,
        @ViewBuilder expandedBackground: @escaping () -> ExpandedBackground
    ) {
        self._presentation = presentation
        self.availableSize = availableSize
        self.safeAreaInsets = safeAreaInsets
        self.topBarHeight = topBarHeight
        self.collapsedHeight = max(1, collapsedHeight)
        self.expandedBottomPadding = expandedBottomPadding
        self.expandedTopInset = expandedTopInset
        self.identifier = accessibilityIdentifier
        self.onCoveredHeightChange = onCoveredHeightChange
        self.accessory = accessory
        self.content = content
        self.actions = actions
        self.expandedBackground = expandedBackground
    }

    private var progress: CGFloat { presentation.expansionProgress }
    private var topInset: CGFloat { expandedTopInset ?? safeAreaInsets.top + topBarHeight + 16 }
    private var maximumPanelHeight: CGFloat {
        max(1, availableSize.height - topInset - actionsHeight - 12 - expandedBottomPadding - safeAreaInsets.bottom)
    }

    public var body: some View {
        VStack(spacing: 12) {
            if !presentation.showsExpandedContent, Accessory.self != EmptyView.self {
                accessory()
                    .padding(.bottom, 1)
                    .padding(.leading, 16 + safeAreaInsets.leading)
                    .padding(.trailing, 16 + safeAreaInsets.trailing)
            }
            ResizableBottomSheetPanel(
                presentation: $presentation,
                collapsedHeight: collapsedHeight,
                maximumHeight: maximumPanelHeight,
                identifier: "\(identifier).panel"
            ) {
                content()
                    .padding(.leading, safeAreaInsets.leading * progress)
                    .padding(.trailing, safeAreaInsets.trailing * progress)
            }
            .padding(.leading, (16 + safeAreaInsets.leading) * (1 - progress))
            .padding(.trailing, (16 + safeAreaInsets.trailing) * (1 - progress))
            .padding(.top, topInset * progress)
            actions()
                .padding(.leading, 16 + safeAreaInsets.leading)
                .padding(.trailing, 16 + safeAreaInsets.trailing)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { actionsHeight = $0 }
        }
        .padding(.bottom, 16 + (expandedBottomPadding - 16) * progress + safeAreaInsets.bottom)
        .frame(width: availableSize.width)
        .background { expandedBackground().opacity(progress) }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
            renderedHeight = max(0, height - safeAreaInsets.bottom)
            if !presentation.showsExpandedContent { onCoveredHeightChange(renderedHeight) }
        }
        .onChange(of: presentation.showsExpandedContent) { _, showsExpandedContent in
            if !showsExpandedContent { onCoveredHeightChange(renderedHeight) }
        }
    }
}

extension View {
    /// 화면 아래에 손가락을 따라 높이가 바뀌는 창을 놓습니다.
    /// 창의 너비와 최대 높이는 이 기능을 붙인 화면의 크기에서 구합니다.
    ///
    /// ```swift
    /// map.beaverResizableBottomSheet(presentation: $presentation) {
    ///     Text("층별 시설을 둘러보세요.")
    /// } actions: {
    ///     Button("시설 보기", action: showFacilities)
    /// }
    /// ```
    public func beaverResizableBottomSheet<SheetContent: View, Actions: View, Accessory: View, Background: View>(
        presentation: Binding<BottomSheetPresentation>,
        topBarHeight: CGFloat = 0,
        collapsedHeight: CGFloat = 376,
        accessibilityIdentifier: String = "resizable-bottom-sheet",
        onCoveredHeightChange: @escaping (CGFloat) -> Void = { _ in },
        @ViewBuilder accessory: @escaping () -> Accessory = { EmptyView() },
        @ViewBuilder content: @escaping () -> SheetContent,
        @ViewBuilder actions: @escaping () -> Actions,
        @ViewBuilder expandedBackground: @escaping () -> Background = { Color(uiColor: .systemBackground) }
    ) -> some View {
        overlay {
            GeometryReader { geometry in
                ResizableBottomSheet(
                    presentation: presentation,
                    availableSize: geometry.size,
                    topBarHeight: topBarHeight,
                    collapsedHeight: collapsedHeight,
                    accessibilityIdentifier: accessibilityIdentifier,
                    onCoveredHeightChange: onCoveredHeightChange,
                    accessory: accessory,
                    content: content,
                    actions: actions,
                    expandedBackground: expandedBackground
                )
                .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
    }
}
