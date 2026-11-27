import SwiftUI
import AVFoundation

struct QRScannerView: UIViewControllerRepresentable {
    var onScanned: (String, UInt16) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> UIViewController {
        let controller = UIViewController()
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
        preview.frame = UIScreen.main.bounds
        preview.videoGravity = .resizeAspectFill
        controller.view.layer.addSublayer(preview)

        context.coordinator.session = session
        DispatchQueue.global(qos: .userInitiated).async {
            session.startRunning()
        }

        return controller
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}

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
                  let value = obj.stringValue else { return }

            // Expected format: airmouse://192.168.1.5:5005 or 192.168.1.5:5005
            let cleaned = value.replacingOccurrences(of: "airmouse://", with: "")
            let parts = cleaned.split(separator: ":")
            guard let hostPart = parts.first else { return }
            let host = String(hostPart)
            let port = parts.count > 1 ? (UInt16(parts[1]) ?? 5005) : 5005

            didScan = true
            session?.stopRunning()
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            parent.onScanned(host, port)
            parent.dismiss()
        }
    }
}
