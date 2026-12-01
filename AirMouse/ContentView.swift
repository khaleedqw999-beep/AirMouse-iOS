import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var udp = UDPClient()
    @StateObject private var motion = MotionManager()
    @StateObject private var screen = ScreenClient()

    @AppStorage("lastHostIP") private var savedHostIP: String = ""
    @State private var ipInput: String = ""
    @State private var showScanner: Bool = false
    @State private var showManualIP: Bool = false
    @State private var touchpadMode: Bool = false
    @State private var showKeyboard: Bool = false
    @State private var showScreen: Bool = false

    @State private var leftPressed: Bool = false
    @State private var rightPressed: Bool = false
    @State private var lastScrollY: CGFloat? = nil

    private let accent = Color(red: 0.0, green: 0.90, blue: 0.63)
    private let cardBg = Color(red: 0.09, green: 0.11, blue: 0.15)
    private let pageBg = Color(red: 0.04, green: 0.05, blue: 0.08)

    var body: some View {
        ZStack {
            pageBg.ignoresSafeArea()

            VStack(spacing: 9) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("AirMouse")
                            .font(.title3.bold())
                            .foregroundColor(.white)
                        HStack(spacing: 6) {
                            Circle()
                                .fill(udp.isConnected ? accent : Color.red)
                                .frame(width: 8, height: 8)
                            Text(udp.statusText)
                                .font(.caption)
                                .foregroundColor(.gray)
                                .lineLimit(1)
                        }
                    }

                    Spacer()

                    Button {
                        showManualIP.toggle()
                    } label: {
                        Image(systemName: "network")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(9)
                            .background(cardBg)
                            .clipShape(Circle())
                    }

                    Button {
                        showScanner = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "qrcode.viewfinder")
                            Text("مسح QR")
                                .font(.subheadline.bold())
                        }
                        .foregroundColor(.black)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 8)
                        .background(accent)
                        .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(cardBg)
                .cornerRadius(15)

                if showManualIP {
                    HStack(spacing: 8) {
                        TextField("IP اللابتوب (مثال: 192.168.1.5)", text: $ipInput)
                            .keyboardType(.decimalPad)
                            .padding(9)
                            .background(Color.black.opacity(0.35))
                            .cornerRadius(10)
                            .foregroundColor(.white)

                        Button("اتصال") {
                            savedHostIP = ipInput.trimmingCharacters(in: .whitespacesAndNewlines)
                            udp.connect(host: savedHostIP, port: 5005)
                            if showScreen {
                                screen.start(host: savedHostIP)
                            }
                            showManualIP = false
                        }
                        .font(.subheadline.bold())
                        .foregroundColor(.black)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(accent)
                        .cornerRadius(10)
                    }
                    .padding(9)
                    .background(cardBg)
                    .cornerRadius(14)
                }

                // Mode & Feature Bar (Screen, Touchpad/Air, Keyboard)
                HStack(spacing: 8) {
                    Button {
                        haptic(.light)
                        showScreen.toggle()
                        if showScreen {
                            touchpadMode = true
                            if motion.isTracking {
                                motion.stop()
                            }
                            screen.start(host: udp.hostIP)
                        } else {
                            screen.stop()
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "display")
                            Text("الشاشة")
                                .font(.caption.bold())
                        }
                        .foregroundColor(showScreen ? accent : .white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(showScreen ? accent.opacity(0.15) : cardBg)
                        .cornerRadius(13)
                        .overlay(
                            RoundedRectangle(cornerRadius: 13)
                                .stroke(showScreen ? accent : Color.white.opacity(0.08), lineWidth: 1)
                        )
                    }

                    Button {
                        haptic(.light)
                        touchpadMode.toggle()
                        if touchpadMode && motion.isTracking {
                            motion.stop()
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: touchpadMode ? "hand.draw.fill" : "gyroscope")
                            Text(touchpadMode ? "ماوس باد" : "هوائي")
                                .font(.caption.bold())
                        }
                        .foregroundColor(touchpadMode ? accent : .white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(touchpadMode ? accent.opacity(0.15) : cardBg)
                        .cornerRadius(13)
                        .overlay(
                            RoundedRectangle(cornerRadius: 13)
                                .stroke(touchpadMode ? accent : Color.white.opacity(0.08), lineWidth: 1)
                        )
                    }

                    Button {
                        haptic(.light)
                        showKeyboard.toggle()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "keyboard")
                            Text("الكيبورد")
                                .font(.caption.bold())
                        }
                        .foregroundColor(showKeyboard ? accent : .white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(showKeyboard ? accent.opacity(0.15) : cardBg)
                        .cornerRadius(13)
                        .overlay(
                            RoundedRectangle(cornerRadius: 13)
                                .stroke(showKeyboard ? accent : Color.white.opacity(0.08), lineWidth: 1)
                        )
                    }
                }

                // On-Screen Keyboard Typing Bar
                if showKeyboard {
                    HStack(spacing: 6) {
                        RemoteTextField(
                            placeholder: "اكتب هنا ليظهر في اللابتوب...",
                            onText: { txt in
                                udp.send(dict: ["type": "text", "text": txt])
                            },
                            onKey: { key in
                                udp.send(dict: ["type": "key", "key": key])
                            }
                        )
                        .frame(height: 34)
                        .padding(.horizontal, 10)
                        .background(Color.black.opacity(0.4))
                        .cornerRadius(10)

                        Button {
                            haptic(.light)
                            udp.send(dict: ["type": "key", "key": "backspace"])
                        } label: {
                            Image(systemName: "delete.left")
                                .font(.subheadline.bold())
                                .foregroundColor(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 8)
                                .background(Color.white.opacity(0.08))
                                .cornerRadius(10)
                        }

                        Button {
                            haptic(.light)
                            udp.send(dict: ["type": "key", "key": "enter"])
                        } label: {
                            Image(systemName: "return")
                                .font(.subheadline.bold())
                                .foregroundColor(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 8)
                                .background(Color.white.opacity(0.08))
                                .cornerRadius(10)
                        }

                        Button {
                            showKeyboard = false
                        } label: {
                            Image(systemName: "xmark")
                                .font(.subheadline.bold())
                                .foregroundColor(.gray)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 8)
                                .background(Color.white.opacity(0.06))
                                .cornerRadius(10)
                        }
                    }
                    .padding(7)
                    .background(cardBg)
                    .cornerRadius(14)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(accent.opacity(0.7), lineWidth: 1)
                    )
                }

                // Live Laptop Screen Mirror Box (Aspect-matched at top!)
                if showScreen {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.black)

                        if let img = screen.currentImage {
                            Image(uiImage: img)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .cornerRadius(14)
                        } else {
                            VStack(spacing: 8) {
                                ProgressView()
                                    .tint(accent)
                                Text(screen.statusMessage.isEmpty ? "جاري تشغيل بث الشاشة..." : screen.statusMessage)
                                    .font(.caption)
                                    .foregroundColor(.gray)
                            }
                            .padding()
                        }
                    }
                    .aspectRatio(
                        screen.currentImage.map { $0.size.width / max($0.size.height, 1) } ?? (16.0 / 9.0),
                        contentMode: .fit
                    )
                    .frame(maxWidth: .infinity)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(accent.opacity(0.6), lineWidth: 1.5)
                    )
                }

                // Center Area: Touchpad OR Air Mouse Clutch + Side Scroll Strip
                HStack(spacing: 10) {
                    if touchpadMode {
                        ZStack {
                            VStack(spacing: 6) {
                                Image(systemName: "hand.point.up.left.fill")
                                    .font(.system(size: showScreen ? 24 : 36))
                                    .foregroundColor(accent)

                                Text("ماوس باد باللمس")
                                    .font(showScreen ? .subheadline.bold() : .headline.bold())
                                    .foregroundColor(.white)

                                Text("سحب = تحريك • لمسة = يسار • إصبعين = يمين")
                                    .font(.caption2)
                                    .foregroundColor(.gray)
                                    .multilineTextAlignment(.center)
                            }
                            .padding(10)
                            .allowsHitTesting(false)

                            TouchPadSurface(
                                sensitivity: motion.sensitivity,
                                onMove: { dx, dy in
                                    udp.send(dict: ["type": "move", "dx": dx, "dy": dy])
                                },
                                onLeftTap: {
                                    haptic(.light)
                                    udp.send(dict: ["type": "click", "button": "left", "action": "tap"])
                                },
                                onRightTap: {
                                    haptic(.medium)
                                    udp.send(dict: ["type": "click", "button": "right", "action": "tap"])
                                },
                                onScroll: { dy in
                                    udp.send(dict: ["type": "scroll", "dy": dy])
                                }
                            )
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 20)
                                .fill(accent.opacity(0.08))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .stroke(accent.opacity(0.45), lineWidth: 1.5)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                    } else {
                        Button {
                            toggleTracking()
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: motion.isTracking ? "gyroscope" : "hand.raised.fill")
                                    .font(.system(size: 38))
                                    .foregroundColor(motion.isTracking ? accent : .white.opacity(0.75))

                                Text(motion.isTracking ? "الماوس الهوائي شغّال" : "تشغيل الماوس الهوائي")
                                    .font(.headline.bold())
                                    .foregroundColor(.white)

                                Text(motion.isTracking ? "حرّك الآيفون كالريموت — اضغط للتجميد" : "اضغط هنا لتفعيل حركة المؤشر")
                                    .font(.caption)
                                    .foregroundColor(.gray)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding()
                            .background(
                                RoundedRectangle(cornerRadius: 20)
                                    .fill(motion.isTracking ? accent.opacity(0.14) : cardBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 20)
                                    .stroke(motion.isTracking ? accent : Color.white.opacity(0.08), lineWidth: 2)
                            )
                        }
                    }

                    // Touch Scroll Strip
                    VStack(spacing: 6) {
                        Image(systemName: "chevron.up")
                            .font(.caption.bold())
                            .foregroundColor(.gray)
                        Spacer()
                        Text("سكرول")
                            .font(.caption2.bold())
                            .foregroundColor(.gray)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.caption.bold())
                            .foregroundColor(.gray)
                    }
                    .frame(width: 62)
                    .frame(maxHeight: .infinity)
                    .padding(.vertical, 12)
                    .background(cardBg)
                    .cornerRadius(18)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
                    .gesture(
                        DragGesture(minimumDistance: 4)
                            .onChanged { value in
                                let y = value.location.y
                                if let prev = lastScrollY {
                                    let delta = prev - y
                                    if abs(delta) >= 5 {
                                        udp.send(dict: ["type": "scroll", "dy": delta > 0 ? 1.5 : -1.5])
                                        lastScrollY = y
                                    }
                                } else {
                                    lastScrollY = y
                                }
                            }
                            .onEnded { _ in
                                lastScrollY = nil
                            }
                    )
                }

                // Compact Sensitivity & Extra Controls
                VStack(spacing: 8) {
                    HStack {
                        Text("الحساسية")
                            .font(.caption)
                            .foregroundColor(.gray)
                        Slider(value: $motion.sensitivity, in: 0.4...3.0, step: 0.1)
                            .tint(accent)
                        Text(String(format: "%.1fx", motion.sensitivity))
                            .font(.caption.monospacedDigit())
                            .foregroundColor(.white)
                            .frame(width: 34)
                    }

                    if !showScreen {
                        HStack(spacing: 7) {
                            Button {
                                motion.remoteGrip.toggle()
                                haptic(.light)
                            } label: {
                                Text(motion.remoteGrip ? "مسكة ريموت" : "مسكة عمودية")
                                    .font(.caption.bold())
                                    .foregroundColor(accent)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(Color.white.opacity(0.06))
                                    .cornerRadius(10)
                            }

                            Button {
                                udp.send(dict: ["type": "key", "key": "left"])
                                haptic(.light)
                            } label: {
                                Text("◀ السابق")
                                    .font(.caption.bold())
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(Color.white.opacity(0.06))
                                    .cornerRadius(10)
                            }

                            Button {
                                udp.send(dict: ["type": "key", "key": "right"])
                                haptic(.light)
                            } label: {
                                Text("التالي ▶")
                                    .font(.caption.bold())
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(Color.white.opacity(0.06))
                                    .cornerRadius(10)
                            }
                        }

                        HStack(spacing: 7) {
                            Button {
                                motion.invertX.toggle()
                                haptic(.light)
                            } label: {
                                Text("عكس أفقي")
                                    .font(.caption.bold())
                                    .foregroundColor(motion.invertX ? accent : .white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 7)
                                    .background(motion.invertX ? accent.opacity(0.15) : Color.white.opacity(0.06))
                                    .cornerRadius(10)
                            }

                            Button {
                                motion.invertY.toggle()
                                haptic(.light)
                            } label: {
                                Text("عكس عمودي")
                                    .font(.caption.bold())
                                    .foregroundColor(motion.invertY ? accent : .white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 7)
                                    .background(motion.invertY ? accent.opacity(0.15) : Color.white.opacity(0.06))
                                    .cornerRadius(10)
                            }
                        }
                    }
                }
                .padding(10)
                .background(cardBg)
                .cornerRadius(15)

                // Left & Right Click Buttons at the BOTTOM (Support press + drag!)
                HStack(spacing: 10) {
                    clickButton(title: "كليك يسار", subtitle: "Left Click", button: "left", isPressed: $leftPressed)
                    clickButton(title: "كليك يمين", subtitle: "Right Click", button: "right", isPressed: $rightPressed)
                }
                .environment(\.layoutDirection, .leftToRight)
                .frame(height: showScreen ? 70 : 80)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .sheet(isPresented: $showScanner) {
            QRScannerView { host, port in
                ipInput = host
                savedHostIP = host
                udp.connect(host: host, port: port)
                if showScreen {
                    screen.start(host: host)
                }
            }
        }
        .onAppear {
            if !savedHostIP.isEmpty && !udp.isConnected {
                ipInput = savedHostIP
                udp.connect(host: savedHostIP, port: 5005)
            }
        }
    }

    private func toggleTracking() {
        haptic(.medium)
        if motion.isTracking {
            motion.stop()
        } else {
            motion.start { dx, dy in
                udp.send(dict: ["type": "move", "dx": dx, "dy": dy])
            }
        }
    }

    private func clickButton(
        title: String,
        subtitle: String,
        button: String,
        isPressed: Binding<Bool>
    ) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.headline.bold())
                .foregroundColor(.white)
            Text(subtitle)
                .font(.caption2)
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(isPressed.wrappedValue ? accent.opacity(0.22) : cardBg)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isPressed.wrappedValue ? accent : Color.white.opacity(0.08), lineWidth: 1.5)
        )
        .scaleEffect(isPressed.wrappedValue ? 0.97 : 1.0)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed.wrappedValue {
                        isPressed.wrappedValue = true
                        haptic(.medium)
                        udp.send(dict: ["type": "click", "button": button, "action": "down"])
                    }
                }
                .onEnded { _ in
                    if isPressed.wrappedValue {
                        isPressed.wrappedValue = false
                        udp.send(dict: ["type": "click", "button": button, "action": "up"])
                    }
                }
        )
    }

    private func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}

private final class BackspaceTextField: UITextField {
    var onBackspaceWhenEmpty: (() -> Void)?

    override func deleteBackward() {
        let wasEmpty = (text ?? "").isEmpty
        super.deleteBackward()
        if wasEmpty {
            onBackspaceWhenEmpty?()
        }
    }
}

private struct RemoteTextField: UIViewRepresentable {
    let placeholder: String
    let onText: (String) -> Void
    let onKey: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onText: onText, onKey: onKey)
    }

    func makeUIView(context: Context) -> BackspaceTextField {
        let tf = BackspaceTextField()
        tf.delegate = context.coordinator
        tf.textColor = .white
        tf.tintColor = UIColor(red: 0.0, green: 0.90, blue: 0.63, alpha: 1.0)
        tf.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: UIColor.lightGray]
        )
        tf.autocorrectionType = .no
        tf.autocapitalizationType = .none
        tf.spellCheckingType = .no
        tf.returnKeyType = .send
        tf.onBackspaceWhenEmpty = {
            onKey("backspace")
        }
        tf.addTarget(context.coordinator, action: #selector(Coordinator.editingChanged(_:)), for: .editingChanged)

        DispatchQueue.main.async {
            tf.becomeFirstResponder()
        }
        return tf
    }

    func updateUIView(_ uiView: BackspaceTextField, context: Context) {}

    final class Coordinator: NSObject, UITextFieldDelegate {
        let onText: (String) -> Void
        let onKey: (String) -> Void
        var prevText: String = ""

        init(onText: @escaping (String) -> Void, onKey: @escaping (String) -> Void) {
            self.onText = onText
            self.onKey = onKey
        }

        @objc func editingChanged(_ tf: UITextField) {
            if tf.markedTextRange != nil { return }
            let curr = tf.text ?? ""
            let prefixCount = zip(prevText, curr).prefix(while: { $0 == $1 }).count
            let deletedCount = prevText.count - prefixCount
            for _ in 0..<deletedCount {
                onKey("backspace")
            }
            let added = String(curr.dropFirst(prefixCount))
            if !added.isEmpty {
                onText(added)
            }
            if curr.hasSuffix(" ") || curr.count > 32 {
                tf.text = ""
                prevText = ""
            } else {
                prevText = curr
            }
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            onKey("enter")
            textField.text = ""
            prevText = ""
            return false
        }
    }
}

private final class MultiTouchPadUIView: UIView {
    var sensitivity: Double = 1.4
    var onMove: ((Double, Double) -> Void)?
    var onLeftTap: (() -> Void)?
    var onRightTap: (() -> Void)?
    var onScroll: ((Double) -> Void)?

    private var activeTouches: [UITouch: CGPoint] = [:]
    private var maxTouchCount: Int = 0
    private var touchStartTime: Date = .distantPast
    private var totalMoved: CGFloat = 0
    private var twoFingerScrollAcc: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if activeTouches.isEmpty {
            touchStartTime = Date()
            totalMoved = 0
            twoFingerScrollAcc = 0
            maxTouchCount = touches.count
        } else {
            maxTouchCount = max(maxTouchCount, activeTouches.count + touches.count)
        }
        for t in touches {
            activeTouches[t] = t.location(in: self)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        if activeTouches.count == 1 && maxTouchCount == 1, let t = touches.first, let prev = activeTouches[t] {
            let loc = t.location(in: self)
            let rawDx = loc.x - prev.x
            let rawDy = loc.y - prev.y
            totalMoved += hypot(rawDx, rawDy)
            let speed = 1.45 * sensitivity
            let dx = Double(rawDx) * speed
            let dy = Double(rawDy) * speed
            if abs(dx) > 0.05 || abs(dy) > 0.05 {
                onMove?(dx, dy)
            }
        } else if activeTouches.count >= 2 {
            var dySum: CGFloat = 0
            var count: CGFloat = 0
            for t in touches {
                if let prev = activeTouches[t] {
                    let loc = t.location(in: self)
                    dySum += (loc.y - prev.y)
                    count += 1
                }
            }
            if count > 0 {
                let avgDy = dySum / count
                totalMoved += abs(avgDy)
                twoFingerScrollAcc += avgDy
                if abs(twoFingerScrollAcc) >= 12 {
                    onScroll?(twoFingerScrollAcc > 0 ? 1.5 : -1.5)
                    twoFingerScrollAcc = 0
                }
            }
        }

        for t in touches {
            activeTouches[t] = t.location(in: self)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        finishTouches(touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        finishTouches(touches)
    }

    private func finishTouches(_ touches: Set<UITouch>) {
        for t in touches {
            activeTouches.removeValue(forKey: t)
        }
        if activeTouches.isEmpty {
            let elapsed = Date().timeIntervalSince(touchStartTime)
            if totalMoved < 12 && elapsed < 0.28 {
                if maxTouchCount >= 2 {
                    onRightTap?()
                } else if maxTouchCount == 1 {
                    onLeftTap?()
                }
            }
            maxTouchCount = 0
            totalMoved = 0
            twoFingerScrollAcc = 0
        }
    }
}

private struct TouchPadSurface: UIViewRepresentable {
    let sensitivity: Double
    let onMove: (Double, Double) -> Void
    let onLeftTap: () -> Void
    let onRightTap: () -> Void
    let onScroll: (Double) -> Void

    func makeUIView(context: Context) -> MultiTouchPadUIView {
        let view = MultiTouchPadUIView()
        updateView(view)
        return view
    }

    func updateUIView(_ uiView: MultiTouchPadUIView, context: Context) {
        updateView(uiView)
    }

    private func updateView(_ view: MultiTouchPadUIView) {
        view.sensitivity = sensitivity
        view.onMove = onMove
        view.onLeftTap = onLeftTap
        view.onRightTap = onRightTap
        view.onScroll = onScroll
    }
}
