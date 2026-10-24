import SwiftUI
import UIKit
@testable import NativelyIos

struct NativeButton: UIViewRepresentable {
    let natively: Bool
    let explicitScale: Bool
    let large: Bool
    func makeUIView(context: Context) -> UIButton {
        let image = UIImage(systemName: "plus", withConfiguration: UIImage.SymbolConfiguration(pointSize: 40, weight: .regular, scale: explicitScale ? .medium : .unspecified))!
        let button: UIButton
        if natively {
            var input = NativelyMeasurementHost.ButtonConfiguration(title: "")
            input.family = 2; input.iconTag = 3; input.iconSymbol = "plus"
            input.iconSize = 40; input.iconSymbolWeight = 400
            input.iosControlSize = large ? 4 : 0
            input.iconImage = explicitScale ? image : try! NativelyTextStyleResolver.systemSymbol(name: "plus", size: 40, weight: 400)
            input.foreground = .black
            button = NativelyMeasurementHost.makeConfiguredButton(input)
        } else {
            var configuration = UIButton.Configuration.glass()
            if large { configuration.buttonSize = .large }
            configuration.image = image
            configuration.baseForegroundColor = .black
            button = UIButton(configuration: configuration)
        }
        return button
    }
    func updateUIView(_ view: UIButton, context: Context) {}
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIButton, context: Context) -> CGSize? {
        uiView.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
    }
}
struct Reference: View {
    let large: Bool
    var body: some View {
        Button {} label: { Label("Add item", systemImage: "plus").font(.system(size: 40)) }
        .labelStyle(.iconOnly).buttonBorderShape(.circle).buttonStyle(.glass)
        .controlSize(large ? .large : .regular).tint(.black)
    }
}
struct Row: View {
    let large: Bool
    let explicit: Bool
    var body: some View {
        VStack {
            Text("\(large ? "Large" : "Default") • \(explicit ? "Explicit medium scale" : "Unspecified scale")").font(.caption)
            HStack(spacing: 30) {
                Reference(large: large)
                NativeButton(natively: false, explicitScale: explicit, large: large)
                NativeButton(natively: true, explicitScale: explicit, large: large)
            }.frame(height: 110)
        }
    }
}
@main struct Probe: App {
    var body: some Scene {
        WindowGroup {
            VStack(spacing: 20) {
                Text("SwiftUI     UIKit     Natively").font(.headline)
                Row(large: false, explicit: false)
                Row(large: true, explicit: false)
                Row(large: false, explicit: true)
                Row(large: true, explicit: true)
            }.frame(maxWidth: .infinity, maxHeight: .infinity).background(.white).preferredColorScheme(.light)
        }
    }
}
