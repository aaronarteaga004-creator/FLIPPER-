import Foundation

struct Operation {
    let command: String
    let help: String
    let location: String
}

@MainActor
final class Engine: ObservableObject {
    static let registry = [
        Operation(command: "scan", help: "Inicia el escaneo BLE", location: "iPhone"),
        Operation(command: "stop", help: "Detiene el escaneo", location: "iPhone"),
        Operation(command: "list", help: "Lista dispositivos vistos", location: "iPhone"),
        Operation(command: "headers", help: "headers dominio.com: cabeceras de seguridad (solo sitios autorizados)", location: "iPhone → red"),
        Operation(command: "dns", help: "dns dominio.com: resuelve IPs", location: "iPhone → red"),
        Operation(command: "port", help: "port host 443: prueba un puerto TCP (solo equipos autorizados)", location: "iPhone → red"),
        Operation(command: "help", help: "Muestra los comandos", location: "iPhone")
    ]
    @Published private(set) var log = ["FLIPPER X. Escribe help."]
    private let ble: BLEService

    init(ble: BLEService) { self.ble = ble }

    func run(_ line: String) async {
        let parts = line.split(separator: " ").map(String.init)
        guard let cmd = parts.first?.lowercased() else { return }
        log.append("> " + line)
        switch cmd {
        case "scan":
            ble.start()
            log.append("Escaneo solicitado. Estado: \(ble.status)")
        case "stop":
            ble.stop()
            log.append("COMPLETADO: escaneo detenido")
        case "list":
            if ble.devices.isEmpty { log.append("Sin dispositivos. Usa scan.") }
            log += ble.sorted.map { "\($0.rssi) dBm  \($0.name)" }
        case "headers":
            guard parts.count == 2 else { log.append("Uso: headers dominio.com"); return }
            await headers(parts[1])
        case "dns":
            guard parts.count == 2 else { log.append("Uso: dns dominio.com"); return }
            log += await Net.dns(parts[1])
        case "port":
            guard parts.count == 3, let n = UInt16(parts[2]) else { log.append("Uso: port host 443"); return }
            log.append(await Net.port(parts[1], n))
        case "help":
            log += Self.registry.map { "\($0.command) [\($0.location)] \($0.help)" }
        default:
            log.append("FALLIDO: operación no registrada")
        }
    }

    private func headers(_ host: String) async {
        guard let url = URL(string: "https://" + host), url.host != nil else {
            log.append("FALLIDO: dominio no válido"); return
        }
        log.append("EJECUTANDO…")
        var req = URLRequest(url: url, timeoutInterval: 10)
        req.httpMethod = "HEAD"
        do {
            let (_, res) = try await URLSession.shared.data(for: req)
            guard let http = res as? HTTPURLResponse else { log.append("FALLIDO: sin respuesta HTTP"); return }
            log.append("HTTP \(http.statusCode) · \(http.url?.host ?? host)")
            for h in ["Strict-Transport-Security", "Content-Security-Policy",
                      "X-Content-Type-Options", "X-Frame-Options", "Referrer-Policy"] {
                log.append(http.value(forHTTPHeaderField: h).map { "✓ \(h): \($0)" } ?? "✗ \(h): ausente")
            }
            log.append("COMPLETADO")
        } catch {
            log.append("FALLIDO: \(error.localizedDescription)")
        }
    }
}
