import Foundation
import Network

enum Net {
    static func dns(_ host: String) async -> [String] {
        await Task.detached { () -> [String] in
            var res: UnsafeMutablePointer<addrinfo>?
            var hints = addrinfo()
            hints.ai_socktype = SOCK_STREAM
            guard getaddrinfo(host, nil, &hints, &res) == 0 else { return ["FALLIDO: no se pudo resolver"] }
            defer { freeaddrinfo(res) }
            var out = Set<String>()
            var p = res
            while let a = p {
                var buf = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(a.pointee.ai_addr, a.pointee.ai_addrlen, &buf, socklen_t(buf.count), nil, 0, NI_NUMERICHOST) == 0 {
                    out.insert(String(cString: buf))
                }
                p = a.pointee.ai_next
            }
            return out.sorted()
        }.value
    }

    static func port(_ host: String, _ number: UInt16) async -> String {
        guard let p = NWEndpoint.Port(rawValue: number) else { return "FALLIDO: puerto no válido" }
        let c = NWConnection(host: NWEndpoint.Host(host), port: p, using: .tcp)
        let q = DispatchQueue(label: "fx.port")
        return await withCheckedContinuation { cont in
            var done = false
            func finish(_ text: String) {
                guard !done else { return }
                done = true
                c.cancel()
                cont.resume(returning: text)
            }
            c.stateUpdateHandler = { state in
                if case .ready = state { finish("Puerto \(number) ABIERTO") }
                if case .failed(let e) = state { finish("Sin conexión: \(e.localizedDescription)") }
            }
            c.start(queue: q)
            q.asyncAfter(deadline: .now() + 5) { finish("Sin respuesta en 5 s (cerrado o filtrado)") }
        }
    }
}
