import Foundation
import Network

final class UDPClient: ObservableObject {
    @Published var isConnected: Bool = false
    @Published var hostIP: String = ""
    @Published var port: UInt16 = 5005

    private var connection: NWConnection?
    private let queue = DispatchQueue(label: "com.khaled.airmouse.udp", qos: .userInteractive)

    func connect(host: String, port: UInt16 = 5005) {
        disconnect()
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let nwPort = NWEndpoint.Port(rawValue: port) else { return }

        DispatchQueue.main.async {
            self.hostIP = trimmed
            self.port = port
        }

        let conn = NWConnection(host: NWEndpoint.Host(trimmed), port: nwPort, using: .udp)
        conn.stateUpdateHandler = { [weak self] state in
            DispatchQueue.main.async {
                switch state {
                case .ready:
                    self?.isConnected = true
                case .failed, .cancelled:
                    self?.isConnected = false
                default:
                    break
                }
            }
        }
        conn.start(queue: queue)
        self.connection = conn
    }

    func disconnect() {
        connection?.cancel()
        connection = nil
        DispatchQueue.main.async {
            self.isConnected = false
        }
    }

    func send(dict: [String: Any]) {
        guard let conn = connection, isConnected else { return }
        guard let data = try? JSONSerialization.data(withJSONObject: dict) else { return }
        conn.send(content: data, completion: .contentProcessed { _ in })
    }
}
