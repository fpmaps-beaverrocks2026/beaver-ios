import SwiftUI

/// 마지막으로 읽은 OCR 줄을 보여주는 디버그 상자 (무대 위).
struct OCRDebugView: View {
    /// OCR이 마지막으로 읽은 줄들 (위에서부터).
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("읽은 글자")
                .font(.caption.weight(.semibold))
            Text(lines.joined(separator: "\n"))
                .font(.caption.monospaced())
                .foregroundStyle(.white.opacity(0.75))
                .lineLimit(6)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.black.opacity(0.6), in: .rect(cornerRadius: 14))
    }
}
