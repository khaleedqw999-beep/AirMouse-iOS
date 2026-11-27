import Foundation
import Network
import UIKit

final class ScreenClient: ObservableObject {
    @Published var currentImage: UIImage? = nil
    @Published var isStreaming: Bool = false
    @Published var statusMessage: String = ""

    private var connection: NWConnection?
    private let queue = DispatchQueue(label: "com.khaled.airmouse.screen", qos: .userInteractive)
    private var buffer = Data()

    func start(host: String, port: UInt16 = 5006) {
        stop()
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let nwPort = NWEndpoint.Port(rawValue: port) else {
            DispatchQueue.main.async {
                self.statusMessage = "اتصل باللابتوب أولاً (مسح QR)"
            }
            return
        }

        DispatchQueue.main.async {
            self.statusMessage = "جاري الاتصال بالشاشة..."
        }

        let tcpOptions = NWProtocolTCP.Options()
        tcpOptions.noDelay = true
        let params = NWParameters(tls: nil, tcp: tcpOptions)

        let conn = NWConnection(host: NWEndpoint.Host(trimmed), port: nwPort, using: params)
        conn.stateUpdateHandler = { [weak self] state in
            DispatchQueue.main.async {
                switch state {
                case .ready:
                    self?.isStreaming = true
                    self?.statusMessage = ""
                case .failed, .cancelled:
                    self?.isStreaming = false
                case .waiting:
                    self?.statusMessage = "في انتظار شاشة اللابتوب..."
                default:
                    break
                }
            }
        }
        self.connection = conn
        conn.start(queue: queue)
        receiveLoop(on: conn)
    }

    func stop() {
        connection?.cancel()
        connection = nil
        queue.async { [weak self] in
            self?.buffer.removeAll(keepingCapacity: false)
        }
        DispatchQueue.main.async {
            self.isStreaming = false
            self.currentImage = nil
            self.statusMessage = ""
        }
    }

    private func receiveLoop(on conn: NWConnection) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self = self else { return }
            if let data = data, !data.isEmpty {
                self.buffer.append(data)
                self.drainLatestFrame()
            }
            if error != nil || isComplete {
                DispatchQueue.main.async {
                    self.isStreaming = false
                    if self.connection != nil {
                        self.statusMessage = "انقطع بث الشاشة"
                    }
                }
                return
            }
            if self.connection === conn {
                self.receiveLoop(on: conn)
            }
        }
    }

    private func drainLatestFrame() {
        var latestJpeg: Data? = nil

        while buffer.count >= 4 {
            let s = buffer.startIndex
            let b0 = UInt32(buffer[s])
            let b1 = UInt32(buffer[s + 1])
            let b2 = UInt32(buffer[s + 2])
            let b3 = UInt32(buffer[s + 3])
            let frameLen = Int((b0 << 24) | (b1 << 16) | (b2 << 8) | b3)

            if frameLen <= 0 || frameLen > 10_000_000 {
                buffer.removeAll(keepingCapacity: false)
                break
            }
            if buffer.count < 4 + frameLen {
                break
            }

            let start = s + 4
            let end = start + frameLen
            latestJpeg = Data(buffer[start..<end])
            buffer.removeFirst(4 + frameLen)
        }

        if let jpeg = latestJpeg, let img = UIImage(data: jpeg) {
            DispatchQueue.main.async {
                self.currentImage = img
            }
        }
    }
}
