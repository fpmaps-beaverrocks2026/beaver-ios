import SwiftUI
import WebKit

struct SetecDrawingScreen: View {
    @Environment(\.dismiss) private var dismiss
    @State private var drawing = Drawing.beaver

    let directory: URL

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("도면", selection: $drawing) {
                    Text("Beaver 배치도").tag(Drawing.beaver)
                    Text("전시실 CAD").tag(Drawing.cad)
                }
                .pickerStyle(.segmented)
                .padding()

                DrawingWebView(directory: directory, drawing: drawing)
                    .id(drawing)
            }
            .navigationTitle("세텍 1층 도면")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }

    private enum Drawing: String {
        case beaver = "Setec_Beaver.svg"
        case cad = "08.전시실전체(CAD)_0122 (1).svg"
    }

    private struct DrawingWebView: UIViewRepresentable {
        let directory: URL
        let drawing: Drawing

        func makeUIView(context: Context) -> WKWebView {
            let view = WKWebView()
            view.underPageBackgroundColor = .white
            let viewer = directory.appending(path: "viewer.html")
            var components = URLComponents()
            components.fragment = drawing.rawValue
            if let fragment = components.string, let url = URL(string: fragment, relativeTo: viewer) {
                view.loadFileURL(url.absoluteURL, allowingReadAccessTo: directory)
            }
            return view
        }

        func updateUIView(_ view: WKWebView, context: Context) {}
    }
}
