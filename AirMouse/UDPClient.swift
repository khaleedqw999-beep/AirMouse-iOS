import Foundation
import Network

final class UDPClient: ObservableObject {
    @Published var isConnected: Bool = false
    @Published var hostIP: String = ""
    @Published var port: UInt16 = 5005
    @Published var statusText: String = "غير متصل"

    private var connection: NWConnection?
    private let queue = DispatchQueue(label: "com.khaled.airmouse.udp", qos: .userInteractive)
    private var pingTimer: DispatchSourceTimer?
    private var hasReceivedPong: Bool = false

    func connect(host: String, port: UInt16 = 5005) {
        disconnect()
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let nwPort = NWEndpoint.Port(rawValue: port) else {
            DispatchQueue.main.async {
                self.statusText = "عنوان IP غير صالح"
            }
            return
        }

        DispatchQueue.main.async {
            self.hostIP = trimmed
            self.port = port
            self.statusText = "جاري الاتصال بـ \(trimmed)..."
        }

        let conn = NWConnection(host: NWEndpoint.Host(trimmed), port: nwPort, using: .udp)
        conn.stateUpdateHandler = { [weak self] state in
            guard let self = self else { return }
            switch state {
            case .ready:
                DispatchQueue.main.async {
                    if !self.hasReceivedPong {
                        self.statusText = "بانتظار RUN_RECEIVER.bat على \(trimmed)"
                    }
                }
                self.startPinging(on: conn)
            case .waiting(let err):
                DispatchQueue.main.async {
                    self.isConnected = false
                    self.statusText = "بانتظار الشبكة المحلية (\(err.localizedDescription))"
                }
            case .failed(let err):
                DispatchQueue.main.async {
                    self.isConnected = false
                    self.statusText = "فشل الاتصال: \(err.localizedDescription)"
                }
            case .cancelled:
                DispatchQueue.main.async {
                    self.isConnected = false
                    self.statusText = "غير متصل"
                }
            default:
                break
            }
        }
        self.connection = conn
        conn.start(queue: queue)
        receiveLoop(on: conn)
    }

    func disconnect() {
        pingTimer?.cancel()
        pingTimer = nil
        hasReceivedPong = false
        connection?.cancel()
        connection = nil
        DispatchQueue.main.async {
            self.isConnected = false
            self.statusText = "غير متصل"
        }
    }

    func send(dict: [String: Any]) {
        guard let conn = connection else { return }
        guard let data = try? JSONSerialization.data(withJSONObject: dict) else { return }
        conn.send(content: data, completion: .contentProcessed { _ in })
    }

    private func startPinging(on conn: NWConnection) {
        pingTimer?.cancel()
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: 1.5)
        timer.setEventHandler { [weak self] in
            guard let self = self, self.connection === conn else { return }
            if let data = try? JSONSerialization.data(withJSONObject: ["type": "ping"]) {
                conn.send(content: data, completion: .contentProcessed { _ in })
            }
        }
        pingTimer = timer
        timer.resume()
    }

    private func receiveLoop(on conn: NWConnection) {
        conn.receiveMessage { [weak self] data, _, _, error in
            guard let self = self else { return }
            if let data = data, !data.isEmpty {
                self.hasReceivedPong = true
                DispatchQueue.main.async {
                    self.isConnected = true
                    self.statusText = "متصل: \(self.hostIP)"
                }
            }
            if error == nil && self.connection === conn {
                self.receiveLoop(on: conn)
            }
        }
    }
}
