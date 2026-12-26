import SwiftUI

extension Color {
    static let fxPurple = Color(red: 0.62, green: 0.25, blue: 1)
    static let fxFuchsia = Color(red: 1, green: 0.16, blue: 0.66)
}

@main
struct FlipperXApp: App {
    @StateObject private var ble: BLEService
    @StateObject private var engine: Engine

    init() {
        let b = BLEService()
        _ble = StateObject(wrappedValue: b)
        _engine = StateObject(wrappedValue: Engine(ble: b))
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                RadarView().tabItem { Label("Radar", systemImage: "dot.radiowaves.left.and.right") }
                ScannerView().tabItem { Label("Visión", systemImage: "viewfinder") }
                ToolsView().tabItem { Label("Tools", systemImage: "wrench.and.screwdriver") }
                TerminalView().tabItem { Label("Ghost", systemImage: "terminal") }
            }
            .environmentObject(ble)
            .environmentObject(engine)
            .tint(.fxFuchsia)
            .preferredColorScheme(.dark)
        }
    }
}
