import SwiftUI
import VisionKit
import CoreMotion
import AVFoundation

struct ScannerView: View {
    @State private var found = "Apunta a un QR, código de barras o texto y tócalo."
    var body: some View {
        VStack {
            if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
                Scanner(found: $found)
            } else {
                Text("Cámara no disponible. Revisa el permiso en Ajustes.").frame(maxHeight: .infinity)
                Button("Pedir permiso") { AVCaptureDevice.requestAccess(for: .video) { _ in DispatchQueue.main.async { found = "Permiso respondido." } } }
            }
            Text(found).textSelection(.enabled).padding()
        }
    }
}

struct Scanner: UIViewControllerRepresentable {
    @Binding var found: String
    func makeUIViewController(context: Context) -> DataScannerViewController {
        let v = DataScannerViewController(recognizedDataTypes: [.barcode(), .text()], isHighlightingEnabled: true)
        v.delegate = context.coordinator
        return v
    }
    func updateUIViewController(_ v: DataScannerViewController, context: Context) { try? v.startScanning() }
    static func dismantleUIViewController(_ v: DataScannerViewController, coordinator: Coordinator) { v.stopScanning() }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let parent: Scanner
        init(_ p: Scanner) { parent = p }
        func dataScanner(_ s: DataScannerViewController, didTapOn item: RecognizedItem) {
            switch item {
            case .barcode(let b): parent.found = b.payloadStringValue ?? "Código sin texto"
            case .text(let t): parent.found = t.transcript
            @unknown default: break
            }
        }
    }
}

final class Sensors: ObservableObject {
    private let motion = CMMotionManager()
    private let altimeter = CMAltimeter()
    @Published var accel = "—"
    @Published var gyro = "—"
    @Published var pressure = "—"
    func start() {
        motion.deviceMotionUpdateInterval = 0.2
        motion.startDeviceMotionUpdates(to: .main) { [weak self] d, _ in
            guard let d else { return }
            self?.accel = String(format: "%.2f  %.2f  %.2f g", d.userAcceleration.x, d.userAcceleration.y, d.userAcceleration.z)
            self?.gyro = String(format: "%.2f  %.2f  %.2f rad/s", d.rotationRate.x, d.rotationRate.y, d.rotationRate.z)
        }
        if CMAltimeter.isRelativeAltitudeAvailable() {
            altimeter.startRelativeAltitudeUpdates(to: .main) { [weak self] d, _ in
                if let d { self?.pressure = String(format: "%.2f kPa", d.pressure.doubleValue) }
            }
        }
    }
    func stop() { motion.stopDeviceMotionUpdates(); altimeter.stopRelativeAltitudeUpdates() }
}

struct ToolsView: View {
    @StateObject private var s = Sensors()
    @State private var torch = false
    var body: some View {
        List {
            Section("Sensores") {
                LabeledContent("Aceleración", value: s.accel)
                LabeledContent("Giro", value: s.gyro)
                LabeledContent("Presión", value: s.pressure)
            }
            Section("Linterna") {
                Button(torch ? "Apagar" : "Encender") { setTorch(!torch) }
            }
            Section("No disponible en esta versión") {
                Text("NFC: requiere cuenta de desarrollador de pago.")
                Text("Sub-GHz, RFID 125 kHz e infrarrojos: el iPhone no tiene ese hardware.")
            }
        }
        .onAppear { s.start() }
        .onDisappear { s.stop() }
    }
    private func setTorch(_ on: Bool) {
        guard let d = AVCaptureDevice.default(for: .video), d.hasTorch, (try? d.lockForConfiguration()) != nil else { return }
        d.torchMode = on ? .on : .off
        d.unlockForConfiguration()
        torch = on
    }
}
