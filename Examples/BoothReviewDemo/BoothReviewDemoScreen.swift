import SwiftUI

struct BoothReviewDemoScreen: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsBoothDetails = false
    @State private var showsReviewForm = false

    let map: IndoorMap
    let boothID: String
    let boothName: String

    var body: some View {
        IndoorMapView(map: map, markers: [], viewportInsets: .init(top: 0, left: 0, bottom: 92, right: 0))
            .beaverBottomSheet(isExpanded: $showsBoothDetails, collapsedHeight: 92, expandedHeight: 232) {
                VStack(alignment: .leading, spacing: BeaverUI.Spacing._8) {
                    if showsBoothDetails {
                        Text(boothName)
                            .beaverTypography(.title2)
                            .accessibilityAddTraits(.isHeader)
                        Text("방문 완료")
                            .beaverTypography(.caption1)
                            .foregroundStyle(.secondary)
                        BeaverUI.UnderlinedButton("평론 남기기") {
                            showsReviewForm = true
                        }
                    } else {
                        BeaverUI.UnderlinedButton("샘플 부스 보기") {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                                showsBoothDetails = true
                            }
                        }
                    }
                }
                .padding(.horizontal, BeaverUI.Spacing._20)
                .padding(.top, BeaverUI.Spacing._8)
            }
            .fullScreenCover(isPresented: $showsReviewForm) {
                BoothReviewScreen(boothID: boothID, boothName: boothName)
            }
    }
}
