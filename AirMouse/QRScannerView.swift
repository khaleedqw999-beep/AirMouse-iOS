import SwiftUI
import AVFoundation

struct QRScannerView: UIViewControllerRepresentable {
    var onScanned: (String, UInt16) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> UIViewController {
        let controller = ScannerViewController()
        let session = AVCaptureSession()

        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            return controller
        }

        session.addInput(input)

        let output = AVCaptureMetadataOutput()
        if session.canAddOutput(output) {
            session.addOutput(output)
            output.setMetadataObjectsDelegate(context.coordinator, queue: .main)
            output.metadataObjectTypes = [.qr]
        }

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        controller.previewLayer = preview
        controller.view.layer.addSublayer(preview)

        context.coordinator.session = session
        DispatchQueue.global(qos: .userInitiated).async {
            session.startRunning()
        }

        return controller
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}

    private final class ScannerViewController: UIViewController {
        var previewLayer: AVCaptureVideoPreviewLayer?

        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            previewLayer?.frame = view.bounds
        }
    }

    final class Coordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate {
        let parent: QRScannerView
        var session: AVCaptureSession?
        private var didScan = false

        init(parent: QRScannerView) {
            self.parent = parent
        }

        func metadataOutput(
            _ output: AVCaptureMetadataOutput,
            didOutput metadataObjects: [AVMetadataObject],
            from connection: AVCaptureConnection
        ) {
            guard !didScan,
                  let obj = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
                  let value = obj.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !value.isEmpty else { return }

            guard let (host, port) = parseEndpoint(from: value) else { return }

            didScan = true
            session?.stopRunning()
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            parent.onScanned(host, port)
            parent.dismiss()
        }

        private func parseEndpoint(from raw: String) -> (String, UInt16)? {
            // Supports airmouse://IP:5005, https://IP:8443, http://IP:5005, IP:5005, or IP
            if raw.contains("://"), let comps = URLComponents(string: raw), let host = comps.host, !host.isEmpty {
                let p = comps.port
                let port: UInt16 = (p == 8443 || p == nil) ? 5005 : UInt16(p!)
                return (host, port)
            }
            let cleaned = raw
                .replacingOccurrences(of: "airmouse://", with: "")
                .replacingOccurrences(of: "https://", with: "")
                .replacingOccurrences(of: "http://", with: "")
            let parts = cleaned.split(separator: ":")
            guard let first = parts.first, !first.isEmpty else { return nil }
            let host = String(first)
            let rawPort = parts.count > 1 ? UInt16(parts[1]) : nil
            let port: UInt16 = (rawPort == 8443 || rawPort == nil) ? 5005 : rawPort!
            return (host, port)
        }
    }
}
