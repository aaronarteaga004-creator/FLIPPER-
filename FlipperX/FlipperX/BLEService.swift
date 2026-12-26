import CoreBluetooth

struct Device: Identifiable {
    let id: UUID
    var name: String
    var rssi: Int
    var services: [String]
    var manufacturer: String?
    var lastSeen: Date
    var history: [Int]
}

final class BLEService: NSObject, ObservableObject, CBCentralManagerDelegate {
    @Published private(set) var devices: [UUID: Device] = [:]
    @Published private(set) var scanning = false
    @Published private(set) var status = "Sin iniciar"
    private var central: CBCentralManager?
    private var wantsScan = false

    var sorted: [Device] { devices.values.sorted { $0.rssi > $1.rssi } }

    func start() {
        wantsScan = true
        if central == nil { central = CBCentralManager(delegate: self, queue: nil) }
        else { scanIfReady() }
    }

    func stop() {
        wantsScan = false
        central?.stopScan()
        scanning = false
    }

    private func scanIfReady() {
        guard wantsScan, central?.state == .poweredOn else { return }
        central?.scanForPeripherals(withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
        scanning = true
    }

    func centralManagerDidUpdateState(_ c: CBCentralManager) {
        switch c.state {
        case .poweredOn: status = "Bluetooth listo"
        case .poweredOff: status = "Activa el Bluetooth"
        case .unauthorized: status = "Permite Bluetooth en Ajustes"
        case .unsupported: status = "Este dispositivo no tiene BLE"
        default: status = "Esperando Bluetooth"
        }
        if c.state == .poweredOn { scanIfReady() } else { scanning = false }
    }

    func centralManager(_ c: CBCentralManager, didDiscover p: CBPeripheral,
                        advertisementData ad: [String: Any], rssi: NSNumber) {
        let value = rssi.intValue
        guard value != 127 else { return } // 127 = lectura no disponible
        let now = Date()
        // Como máximo una actualización por segundo y dispositivo
        if let old = devices[p.identifier], now.timeIntervalSince(old.lastSeen) < 1 { return }
        var d = devices[p.identifier] ?? Device(id: p.identifier, name: "Sin nombre",
            rssi: value, services: [], manufacturer: nil, lastSeen: now, history: [])
        if let n = ad[CBAdvertisementDataLocalNameKey] as? String ?? p.name { d.name = n }
        if let s = ad[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] { d.services = s.map(\.uuidString) }
        if let m = ad[CBAdvertisementDataManufacturerDataKey] as? Data {
            d.manufacturer = m.map { String(format: "%02X", $0) }.joined()
        }
        d.rssi = value
        d.lastSeen = now
        d.history = Array((d.history + [value]).suffix(60))
        devices[p.identifier] = d
    }

    func csv() -> String {
        func q(_ s: String) -> String {
            let safe = "=+-@".contains(s.first ?? " ") ? "'" + s : s
            return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        let rows = sorted.map { d in
            [q(d.id.uuidString), q(d.name), String(d.rssi), q(d.services.joined(separator: " ")),
             q(d.manufacturer ?? ""), q(d.lastSeen.ISO8601Format())].joined(separator: ",")
        }
        return (["id,nombre,rssi,servicios,fabricante_hex,visto"] + rows).joined(separator: "\n")
    }
}
