import AppKit
import AVFoundation
import Cocoa
import CoreAudio

class VolumeViewController: NSCustomTouchBarItem, TouchBarPreviewSource {
    let previewChanges = PreviewChanges()
    private(set) var sliderItem: CustomSlider!
    private var currentDeviceId: AudioObjectID = AudioObjectID(0)

    // CoreAudio removes a listener only when it gets the same block object back, so each listener is
    // stored once instead of passing a method reference (a new block per call). The blocks capture self
    // weakly: the previous method references retained the item, so every replaced item stayed alive and
    // kept reacting to volume changes (116 instances after 1.5 h on an M1).
    private var routeListener: AudioObjectPropertyListenerBlock?
    private var volumeListener: AudioObjectPropertyListenerBlock?

    /// Setting the volume takes ~17 ms and the mute flag ~12 ms (median on an M1, p95 over 50 ms together),
    /// which held the main thread on every slider movement. Values are applied on this queue instead, and
    /// a drag only sends the newest value once the previous one is done.
    private let applyQueue = DispatchQueue(label: "io.github.jotage0410.toque.volume")
    private var pendingVolume: Float32? // main thread
    private var isApplying = false // main thread

    init(identifier: NSTouchBarItem.Identifier, image: NSImage? = nil) {
        super.init(identifier: identifier)

        if image == nil {
            sliderItem = CustomSlider()
        } else {
            sliderItem = CustomSlider(knob: image!)
        }
        sliderItem.target = self
        sliderItem.action = #selector(VolumeViewController.sliderValueChanged(_:))
        sliderItem.minValue = 0.0
        sliderItem.maxValue = 100.0
        sliderItem.floatValue = getInputGain() * 100

        view = sliderItem
        sliderItem.applyDefaultTouchBarWidth()

        routeListener = { [weak self] _, _ in DispatchQueue.main.async { self?.audioRouteChanged() } }
        volumeListener = { [weak self] _, _ in DispatchQueue.main.async { self?.showCurrentVolume() } }

        currentDeviceId = defaultDeviceID
        addAudioRouteChangedListener()
        addCurrentAudioVolumeChangedListener()
    }

    private var routeAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain)

    private var volumeAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
        mScope: kAudioDevicePropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain)

    private func addAudioRouteChangedListener() {
        guard let listener = routeListener else { return }
        AudioObjectAddPropertyListenerBlock(AudioObjectID(bitPattern: kAudioObjectSystemObject), &routeAddress, nil, listener)
    }

    private func audioRouteChanged() {
        removeLastAudioVolumeChangeListener()
        currentDeviceId = defaultDeviceID
        addCurrentAudioVolumeChangedListener()
        showCurrentVolume()
    }

    private func addCurrentAudioVolumeChangedListener() {
        guard let listener = volumeListener else { return }
        AudioObjectAddPropertyListenerBlock(currentDeviceId, &volumeAddress, nil, listener)
    }

    private func removeLastAudioVolumeChangeListener() {
        guard let listener = volumeListener else { return }
        AudioObjectRemovePropertyListenerBlock(currentDeviceId, &volumeAddress, nil, listener)
    }

    private func showCurrentVolume() {
        let before = sliderItem.floatValue
        sliderItem.showSystemValue(getInputGain() * 100)
        if sliderItem.floatValue != before { previewChanges.send() }
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        removeLastAudioVolumeChangeListener()
        if let listener = routeListener {
            AudioObjectRemovePropertyListenerBlock(AudioObjectID(bitPattern: kAudioObjectSystemObject), &routeAddress, nil, listener)
        }
        sliderItem.unbind(NSBindingName.value)
    }

    @objc func sliderValueChanged(_ sender: Any) {
        if let sliderItem = sender as? NSSlider {
            previewChanges.send()
            pendingVolume = Float32(sliderItem.intValue) / 100.0
            applyPendingVolume()
        }
    }

    private func applyPendingVolume() {
        guard !isApplying, let volume = pendingVolume else { return }
        pendingVolume = nil
        isApplying = true
        applyQueue.async { [weak self] in
            _ = self?.setInputGain(volume)
            DispatchQueue.main.async {
                self?.isApplying = false
                self?.applyPendingVolume()
            }
        }
    }

    private var defaultDeviceID: AudioObjectID {
        var deviceID: AudioObjectID = AudioObjectID(0)
        var size: UInt32 = UInt32(MemoryLayout<AudioObjectID>.size)
        var address: AudioObjectPropertyAddress = AudioObjectPropertyAddress()
        address.mSelector = AudioObjectPropertySelector(kAudioHardwarePropertyDefaultOutputDevice)
        address.mScope = AudioObjectPropertyScope(kAudioObjectPropertyScopeGlobal)
        address.mElement = AudioObjectPropertyElement(kAudioObjectPropertyElementMain)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &deviceID)
        return deviceID
    }

    private func getInputGain() -> Float32 {
        var volume: Float32 = 0.5
        var size: UInt32 = UInt32(MemoryLayout.size(ofValue: volume))
        var address: AudioObjectPropertyAddress = AudioObjectPropertyAddress()
        address.mSelector = AudioObjectPropertySelector(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
        address.mScope = AudioObjectPropertyScope(kAudioDevicePropertyScopeOutput)
        address.mElement = AudioObjectPropertyElement(kAudioObjectPropertyElementMain)
        AudioObjectGetPropertyData(defaultDeviceID, &address, 0, nil, &size, &volume)
        return volume
    }

    private func setInputGain(_ volume: Float32) -> OSStatus {
        var inputVolume: Float32 = volume

        // Only touch the mute flag when it has to change: writing it costs ~12 ms each time.
        let mute = inputVolume == 0.0 ? 1 : 0
        if isMuted != (mute == 1) {
            _ = setMute(mute: mute)
        }

        let size: UInt32 = UInt32(MemoryLayout.size(ofValue: inputVolume))
        var address: AudioObjectPropertyAddress = AudioObjectPropertyAddress()
        address.mScope = AudioObjectPropertyScope(kAudioDevicePropertyScopeOutput)
        address.mElement = AudioObjectPropertyElement(kAudioObjectPropertyElementMain)
        address.mSelector = AudioObjectPropertySelector(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
        return AudioObjectSetPropertyData(defaultDeviceID, &address, 0, nil, size, &inputVolume)
    }

    private var isMuted: Bool? {
        var muteVal: UInt32 = 0
        var size = UInt32(MemoryLayout.size(ofValue: muteVal))
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(defaultDeviceID, &address, 0, nil, &size, &muteVal) == noErr else { return nil }
        return muteVal != 0
    }

    private func setMute(mute: Int) -> OSStatus {
        var muteVal: Int = mute
        var address: AudioObjectPropertyAddress = AudioObjectPropertyAddress()
        address.mSelector = AudioObjectPropertySelector(kAudioDevicePropertyMute)
        let size: UInt32 = UInt32(MemoryLayout.size(ofValue: muteVal))
        address.mScope = AudioObjectPropertyScope(kAudioDevicePropertyScopeOutput)
        address.mElement = AudioObjectPropertyElement(kAudioObjectPropertyElementMain)
        return AudioObjectSetPropertyData(defaultDeviceID, &address, 0, nil, size, &muteVal)
    }
}

// MARK: - Volume cord (Elástica)

/// The output volume and mute flag of the default device, shared by the cord. Reads are cached and refreshed by
/// CoreAudio listeners; writes go to a background queue (setting the volume costs ~17 ms) and a drag only sends
/// the newest value once the previous one is done, like VolumeViewController.
final class SystemVolume {
    static let shared = SystemVolume()
    static let changed = Notification.Name("io.github.jotage0410.toque.systemVolumeChanged")

    private(set) var volume: Float = 0.5
    private(set) var muted = false

    private var device = AudioObjectID(0)
    private let queue = DispatchQueue(label: "io.github.jotage0410.toque.cordVolume")
    private var pending: Float?
    private var applying = false
    private var listener: AudioObjectPropertyListenerBlock?
    private var routeListener: AudioObjectPropertyListenerBlock?

    private var volumeAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
        mScope: kAudioDevicePropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain)
    private var muteAddress = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyMute,
        mScope: kAudioDevicePropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain)
    private var routeAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain)

    private init() {
        listener = { [weak self] _, _ in self?.refresh() }
        routeListener = { [weak self] _, _ in self?.attach() }
        if let routeListener = routeListener {
            AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &routeAddress, DispatchQueue.main, routeListener)
        }
        attach()
    }

    private func attach() {
        if let listener = listener, device != 0 {
            AudioObjectRemovePropertyListenerBlock(device, &volumeAddress, DispatchQueue.main, listener)
            AudioObjectRemovePropertyListenerBlock(device, &muteAddress, DispatchQueue.main, listener)
        }
        var id = AudioObjectID(0)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &routeAddress, 0, nil, &size, &id)
        device = id
        if let listener = listener {
            AudioObjectAddPropertyListenerBlock(device, &volumeAddress, DispatchQueue.main, listener)
            AudioObjectAddPropertyListenerBlock(device, &muteAddress, DispatchQueue.main, listener)
        }
        refresh()
    }

    private func refresh() {
        var value: Float32 = volume
        var size = UInt32(MemoryLayout<Float32>.size)
        if AudioObjectGetPropertyData(device, &volumeAddress, 0, nil, &size, &value) == noErr, pending == nil, !applying {
            volume = value
        }
        var mute: UInt32 = 0
        size = UInt32(MemoryLayout<UInt32>.size)
        if AudioObjectGetPropertyData(device, &muteAddress, 0, nil, &size, &mute) == noErr {
            muted = mute != 0
        }
        // Never while `shared` is being created (see CordView.init).
        DispatchQueue.main.async { NotificationCenter.default.post(name: Self.changed, object: self) }
    }

    /// Shows the new value at once and applies it in the background. Above zero it also unmutes, at zero it mutes.
    func set(_ value: Float) {
        volume = min(1, max(0, value))
        muted = volume == 0
        pending = volume
        apply()
    }

    private func apply() {
        guard !applying, let value = pending else { return }
        pending = nil
        applying = true
        let device = self.device
        queue.async { [weak self] in
            guard let self = self else { return }
            var mute: UInt32 = value == 0 ? 1 : 0
            var current: UInt32 = 0
            var size = UInt32(MemoryLayout<UInt32>.size)
            var muteAddress = self.muteAddress
            if AudioObjectGetPropertyData(device, &muteAddress, 0, nil, &size, &current) == noErr, current != mute {
                AudioObjectSetPropertyData(device, &muteAddress, 0, nil, size, &mute)
            }
            var volume = Float32(value)
            var volumeAddress = self.volumeAddress
            AudioObjectSetPropertyData(device, &volumeAddress, 0, nil, UInt32(MemoryLayout<Float32>.size), &volume)
            DispatchQueue.main.async {
                self.applying = false
                self.apply()
            }
        }
    }
}

/// "type": "volumeCord". Fills the free middle of the main bar.
final class VolumeCordBarItem: NSCustomTouchBarItem {
    override init(identifier: NSTouchBarItem.Identifier) {
        super.init(identifier: identifier)
        view = CordView(frame: NSRect(x: 0, y: 0, width: 200, height: TouchBarMetrics.height))
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// A taut string between two pins: the yellow part is the volume and a bead marks it. Drag it sideways to change
/// the volume by the distance moved (not by where the finger lands, so a stray touch never blasts the sound);
/// let go and it vibrates and settles. A touch on any button of the bar makes it tremble a little.
final class CordView: NSView {
    private static let yellow = NSColor(red: 1, green: 0.882, blue: 0.290, alpha: 1)
    private static let paper = NSColor(red: 0.965, green: 0.973, blue: 0.945, alpha: 1)
    private static let mango = NSColor(red: 1, green: 0.478, blue: 0.184, alpha: 1)

    private let rest = CAShapeLayer()
    private let fill = CAShapeLayer()
    private let pins = CAShapeLayer()
    private let bead = CAShapeLayer()
    private let label = CATextLayer()

    private let inset: CGFloat = 14
    private let points = 56

    // Vibration: amplitude, where it was plucked and when.
    private var amplitude: CGFloat = 0
    private var pluckAt: CGFloat = 0.5
    private var pluckTime: CFTimeInterval = 0
    // While the finger holds it: where, how far it is pulled, since when.
    private var pull: (u: CGFloat, since: CFTimeInterval)?
    private var drag: (u: CGFloat, volume: Float, moved: Bool)?
    private var lastStep = 0
    private var timer: Timer?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        setContentCompressionResistancePriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        widthAnchor.constraint(greaterThanOrEqualToConstant: 80).isActive = true

        rest.fillColor = nil
        rest.strokeColor = Self.paper.withAlphaComponent(0.24).cgColor
        rest.lineWidth = 1.6
        rest.lineCap = .round
        fill.fillColor = nil
        fill.lineWidth = 2.4
        fill.lineCap = .round
        pins.fillColor = Self.paper.cgColor
        bead.lineWidth = 2
        label.font = NSFont.monospacedSystemFont(ofSize: 9, weight: .semibold)
        label.fontSize = 9
        label.foregroundColor = Self.yellow.cgColor
        label.alignmentMode = .center
        label.contentsScale = 2
        label.opacity = 0
        [rest, fill, pins, bead, label].forEach { layer?.addSublayer($0) }

        let touches = CordTouchRecognizer()
        touches.onBegan = { [weak self] x in self?.began(x) }
        touches.onMoved = { [weak self] x in self?.moved(x) }
        touches.onEnded = { [weak self] in self?.ended() }
        touches.allowedTouchTypes = .direct
        addGestureRecognizer(touches)

        // Created before listening: its first reading posts a change, and a listener asking for `shared` while it
        // is still being created crashed (dispatch_once called recursively).
        _ = SystemVolume.shared
        NotificationCenter.default.addObserver(self, selector: #selector(volumeChanged), name: SystemVolume.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(buttonPressed(_:)), name: TouchBarMotion.elasticaNotification, object: nil)
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        timer?.invalidate()
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: TouchBarMetrics.height)
    }

    override func layout() {
        super.layout()
        draw(at: CACurrentMediaTime())
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else { return }
        // The bar is falling into place: the cord gets stretched and twangs once it has landed.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.52) { [weak self] in self?.pluck(at: 0.5, amplitude: 8) }
    }

    // MARK: Touch

    private var span: CGFloat { max(1, bounds.width - 2 * inset) }

    private func u(_ x: CGFloat) -> CGFloat { min(0.97, max(0.03, (x - inset) / span)) }

    private func began(_ x: CGFloat) {
        HapticFeedback.instance.tap(type: .weak)
        drag = (u(x), SystemVolume.shared.volume, false)
        lastStep = Int((SystemVolume.shared.volume * 16).rounded())
        pull = (u(x), CACurrentMediaTime())
        label.opacity = 1
        run()
    }

    private func moved(_ x: CGFloat) {
        guard var current = drag else { return }
        let position = u(x)
        pull?.u = position
        if abs(position - current.u) > 0.008 { current.moved = true }
        drag = current
        if current.moved {
            SystemVolume.shared.set(current.volume + Float(position - current.u))
            let step = Int((SystemVolume.shared.volume * 16).rounded())
            if step != lastStep {
                lastStep = step
                HapticFeedback.instance.tap(type: .weak)
            }
        }
        run()
    }

    private func ended() {
        let at = pull?.u ?? 0.5
        pull = nil
        drag = nil
        label.opacity = 0
        HapticFeedback.instance.tap(type: .back)
        pluck(at: at, amplitude: 6.5)
    }

    @objc private func volumeChanged() {
        if timer == nil { draw(at: CACurrentMediaTime()) }
    }

    /// A button of this bar was touched: tremble from the side it is on.
    @objc private func buttonPressed(_ note: Notification) {
        guard note.userInfo?["down"] as? Bool ?? true else { return } // only the press, not the release
        guard let root = note.object as? NSView, isDescendant(of: root), let x = note.userInfo?["x"] as? CGFloat else { return }
        let local = convert(NSPoint(x: x, y: 0), from: root).x
        pluck(at: local < bounds.midX ? 0.04 : 0.96, amplitude: 3.2)
    }

    // MARK: Physics and drawing

    func pluck(at position: CGFloat, amplitude: CGFloat) {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        pluckAt = min(0.95, max(0.05, position))
        self.amplitude = amplitude
        pluckTime = CACurrentMediaTime()
        run()
    }

    private func run() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        tick()
    }

    private func tick() {
        let now = CACurrentMediaTime()
        draw(at: now)
        let alive = pull != nil || amplitude * CGFloat(exp(-(now - pluckTime) / 0.32)) > 0.05
        if !alive {
            timer?.invalidate()
            timer = nil
        }
    }

    /// Downward displacement (points) of the string at `u` (0...1).
    private func displacement(_ u: CGFloat, at now: CFTimeInterval) -> CGFloat {
        if let pull = pull {
            let k = CGFloat(min(1, (now - pull.since) / 0.09))
            let depth = 6.5 * (1 - pow(1 - k, 3))
            return depth * (u < pull.u ? u / pull.u : (1 - u) / (1 - pull.u))
        }
        let t = max(0, now - pluckTime)
        let shape = 0.6 * (u < pluckAt ? u / pluckAt : (1 - u) / (1 - pluckAt)) + 0.4 * sin(.pi * u)
        return amplitude * CGFloat(exp(-t / 0.32) * cos(2 * .pi * 7.5 * t)) * shape
    }

    private func draw(at now: CFTimeInterval) {
        guard bounds.width > 2 * inset else { return }
        let flipped = layer?.contentsAreFlipped() ?? false
        let down: CGFloat = flipped ? 1 : -1
        let midY = bounds.midY
        let x1 = inset
        let x2 = bounds.width - inset
        let line = (0...points).map { i -> CGPoint in
            let u = CGFloat(i) / CGFloat(points)
            return CGPoint(x: x1 + u * (x2 - x1), y: midY + down * displacement(u, at: now))
        }
        let volume = SystemVolume.shared.volume
        let muted = SystemVolume.shared.muted
        let k = max(1, min(points, Int((CGFloat(volume) * CGFloat(points)).rounded())))
        func path(_ part: ArraySlice<CGPoint>) -> CGPath {
            let path = CGMutablePath()
            path.addLines(between: Array(part))
            return path
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        fill.path = path(line[0...k])
        rest.path = path(line[k...])
        fill.strokeColor = (muted ? Self.mango.withAlphaComponent(0.7) : Self.yellow).cgColor
        fill.lineDashPattern = muted ? [2, 4] : nil

        let pinPath = CGMutablePath()
        pinPath.addEllipse(in: CGRect(x: x1 - 2.6, y: midY - 2.6, width: 5.2, height: 5.2))
        pinPath.addEllipse(in: CGRect(x: x2 - 2.6, y: midY - 2.6, width: 5.2, height: 5.2))
        pins.path = pinPath

        let at = line[Int((CGFloat(volume) * CGFloat(points)).rounded())]
        bead.path = CGPath(ellipseIn: CGRect(x: at.x - 4, y: at.y - 4, width: 8, height: 8), transform: nil)
        bead.fillColor = (muted ? Self.mango : Self.yellow).cgColor
        bead.strokeColor = (TouchBarMotion.pressedTint.usingColorSpace(.sRGB) ?? .black).cgColor

        label.string = "\(Int((volume * 100).rounded()))%"
        let pulledDown = (at.y - midY) * down > 1
        let labelY = pulledDown ? at.y - down * 12 : at.y + down * 9
        label.frame = CGRect(x: at.x - 18, y: labelY - 6, width: 36, height: 12)
        CATransaction.commit()
    }
}

/// One finger on the cord: reports where it lands, moves and leaves. More fingers are left to the bar's gestures.
/// It declares the gesture to AppKit (began, changed, ended): left in "possible", the system could stop sending the
/// finger's moves halfway, which left the cord pulled and the volume unchanged.
final class CordTouchRecognizer: NSGestureRecognizer, PointerTouchRecognizer {
    var onBegan: (CGFloat) -> Void = { _ in }
    var onMoved: (CGFloat) -> Void = { _ in }
    var onEnded: () -> Void = {}
    private var active = false

    private func x(_ event: NSEvent) -> CGFloat? {
        guard let view = view else { return nil }
        let touches = event.touches(matching: .touching, in: view)
        guard touches.count == 1, let touch = touches.first else { return nil }
        return touch.location(in: view).x
    }

    private func finish(_ final: NSGestureRecognizer.State) {
        guard active else { return }
        active = false
        onEnded()
        state = final
    }

    override func touchesBegan(with event: NSEvent) {
        super.touchesBegan(with: event)
        if !active, let x = x(event) {
            active = true
            onBegan(x)
            state = .began
        } else if active {
            // A second finger: a bar gesture, not the cord.
            finish(.cancelled)
        }
    }

    override func touchesMoved(with event: NSEvent) {
        super.touchesMoved(with: event)
        guard active, let x = x(event) else { return }
        onMoved(x)
        state = .changed
    }

    override func touchesEnded(with event: NSEvent) {
        super.touchesEnded(with: event)
        finish(.ended)
    }

    override func touchesCancelled(with event: NSEvent) {
        super.touchesCancelled(with: event)
        finish(.cancelled)
    }

    override func reset() {
        super.reset()
        if active {
            active = false
            onEnded()
        }
    }

    // MARK: The bar on screen: drag the cord with the mouse

    func pointerBegan(at point: NSPoint) {
        guard !active else { return }
        active = true
        onBegan(point.x)
    }

    func pointerMoved(at point: NSPoint) {
        guard active else { return }
        onMoved(point.x)
    }

    func pointerEnded(at _: NSPoint, cancelled _: Bool) {
        // Let go anywhere: the cord settles either way (a drag often ends off the cord).
        guard active else { return }
        active = false
        onEnded()
    }
}
