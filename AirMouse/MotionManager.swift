import Foundation
import CoreMotion

final class MotionManager: ObservableObject {
    @Published var isTracking: Bool = false
    @Published var sensitivity: Double = 1.4
    @Published var remoteGrip: Bool = true // true = TV remote flat, false = upright
    @Published var invertX: Bool = false
    @Published var invertY: Bool = false

    private let motion = CMMotionManager()
    private let queue: OperationQueue = {
        let q = OperationQueue()
        q.name = "com.khaled.airmouse.motion"
        q.qualityOfService = .userInteractive
        return q
    }()

    func start(onMove: @escaping (Double, Double) -> Void) {
        guard motion.isDeviceMotionAvailable else { return }
        motion.deviceMotionUpdateInterval = 1.0 / 60.0

        DispatchQueue.main.async {
            self.isTracking = true
        }

        motion.startDeviceMotionUpdates(to: queue) { [weak self] data, _ in
            guard let self = self, let data = data else { return }
            let rate = data.rotationRate

            // CoreMotion rotationRate is in rad/s
            var rawX = self.remoteGrip ? -rate.z : -rate.y
            var rawY = -rate.x
            if self.invertX { rawX = -rawX }
            if self.invertY { rawY = -rawY }

            // Deadzone eliminates tiny hand jitter when holding still
            let deadzone = 0.032
            let filteredX = abs(rawX) > deadzone ? rawX : 0.0
            let filteredY = abs(rawY) > deadzone ? rawY : 0.0

            if filteredX == 0.0 && filteredY == 0.0 { return }

            let scale = 22.0 * self.sensitivity
            onMove(filteredX * scale, filteredY * scale)
        }
    }

    func stop() {
        motion.stopDeviceMotionUpdates()
        DispatchQueue.main.async {
            self.isTracking = false
        }
    }
}
