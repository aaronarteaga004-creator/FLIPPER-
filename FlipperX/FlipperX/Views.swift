import SwiftUI

struct RadarView: View {
    @EnvironmentObject var ble: BLEService

    var body: some View {
        NavigationStack {
            List {
                Section {
                    radar.frame(height: 300).listRowBackground(Color.black)
                    Text("La distancia al centro sigue la señal. El ángulo no indica dirección real.")
                        .font(.caption).foregroundStyle(.secondary)
                    Button(ble.scanning ? "Detener escaneo" : "Escanear") {
                        ble.scanning ? ble.stop() : ble.start()
                    }
                    Text(ble.status).foregroundStyle(.secondary)
                }
                ForEach(ble.sorted) { d in
                    VStack(alignment: .leading) {
                        HStack { Text(d.name); Spacer(); Text("\(d.rssi) dBm").monospacedDigit().foregroundStyle(Color.fxPurple) }
                        if !d.services.isEmpty { Text("Servicios: " + d.services.joined(separator: ", ")).font(.caption) }
                        if let m = d.manufacturer { Text("Fabricante: " + m).font(.caption.monospaced()).lineLimit(1) }
                    }
                }
            }
            .navigationTitle("FLIPPER X")
            .toolbar { ShareLink("Exportar", item: ble.csv()).disabled(ble.devices.isEmpty) }
        }
    }

    private var radar: some View {
        TimelineView(.animation(paused: !ble.scanning)) { time in
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let r = min(size.width, size.height) / 2 - 6
                func point(_ angle: Double, _ dist: Double) -> CGPoint {
                    CGPoint(x: c.x + cos(angle) * dist, y: c.y + sin(angle) * dist)
                }
                for i in 1...4 {
                    let s = r * Double(i) / 4
                    ctx.stroke(Path(ellipseIn: CGRect(x: c.x - s, y: c.y - s, width: s * 2, height: s * 2)),
                               with: .color(.fxPurple.opacity(0.35)))
                }
                if ble.scanning {
                    let a = time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3) / 3 * 2 * .pi
                    var sweep = Path(); sweep.move(to: c); sweep.addLine(to: point(a, r))
                    ctx.stroke(sweep, with: .color(.fxFuchsia), lineWidth: 2)
                }
                for d in ble.sorted {
                    let a = Double(d.id.uuid.0) / 255 * 2 * .pi
                    let strength = min(max(Double(-d.rssi - 30) / 70, 0.05), 1)
                    let p = point(a, r * strength)
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)), with: .color(.fxFuchsia))
                }
            }
        }
        .accessibilityLabel("Radar con \(ble.devices.count) dispositivos")
    }
}

struct TerminalView: View {
    @EnvironmentObject var engine: Engine
    @State private var input = ""

    var body: some View {
        VStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(engine.log.enumerated()), id: \.offset) { Text($0.element) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .defaultScrollAnchor(.bottom)
            TextField("comando", text: $input)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .onSubmit {
                    let line = input
                    input = ""
                    Task { await engine.run(line) }
                }
        }
        .font(.system(.footnote, design: .monospaced))
        .padding()
        .background(.black)
    }
}
