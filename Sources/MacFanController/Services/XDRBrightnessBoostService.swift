import AppKit
import CoreGraphics
import Foundation
import Metal
import QuartzCore

@MainActor
public final class XDRBrightnessBoostService {
    public static let shared = XDRBrightnessBoostService()

    @MainActor
    private final class EDRTriggerEntry {
        let displayID: CGDirectDisplayID
        let window: NSWindow
        let metalLayer: CAMetalLayer
        let commandQueue: MTLCommandQueue
        var intensity: Double

        init?(screen: NSScreen, displayID: CGDirectDisplayID, intensity: Double, device: MTLDevice, commandQueue: MTLCommandQueue) {
            self.displayID = displayID
            self.intensity = intensity
            self.commandQueue = commandQueue

            let origin = NSPoint(x: screen.frame.minX, y: screen.frame.maxY - 1.0)
            let win = NSWindow(
                contentRect: NSRect(origin: origin, size: NSSize(width: 1, height: 1)),
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            win.isOpaque = true
            win.backgroundColor = .clear
            win.alphaValue = 1.0
            win.ignoresMouseEvents = true
            win.hasShadow = false
            win.isReleasedWhenClosed = false
            win.isRestorable = false
            win.level = .screenSaver
            win.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]

            let hostView = NSView(frame: NSRect(x: 0, y: 0, width: 1, height: 1))
            hostView.wantsLayer = true

            let layer = CAMetalLayer()
            layer.device = device
            layer.pixelFormat = .rgba16Float
            layer.colorspace = CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3)
            layer.wantsExtendedDynamicRangeContent = true
            layer.isOpaque = true
            layer.drawableSize = CGSize(width: 1, height: 1)
            layer.frame = CGRect(x: 0, y: 0, width: 1, height: 1)
            hostView.layer = layer

            win.contentView = hostView
            win.orderFrontRegardless()

            self.window = win
            self.metalLayer = layer
        }

        func updateFrame(for screen: NSScreen) {
            let origin = NSPoint(x: screen.frame.minX, y: screen.frame.maxY - 1.0)
            window.setFrameOrigin(origin)
        }

        func renderFrame(maxPotentialEDR: Double) {
            guard let drawable = metalLayer.nextDrawable() else { return }
            let headroomSpan = max(0.5, min(6.0, maxPotentialEDR - 1.0))
            let edrValue = 1.0 + max(0.0, min(1.0, intensity)) * headroomSpan

            let descriptor = MTLRenderPassDescriptor()
            descriptor.colorAttachments[0].texture = drawable.texture
            descriptor.colorAttachments[0].loadAction = .clear
            descriptor.colorAttachments[0].storeAction = .store
            descriptor.colorAttachments[0].clearColor = MTLClearColor(
                red: edrValue,
                green: edrValue,
                blue: edrValue,
                alpha: 1.0
            )

            guard let cmdBuf = commandQueue.makeCommandBuffer(),
                  let encoder = cmdBuf.makeRenderCommandEncoder(descriptor: descriptor) else {
                return
            }
            encoder.endEncoding()
            cmdBuf.present(drawable)
            cmdBuf.commit()
        }

        func close() {
            window.orderOut(nil)
            window.close()
        }
    }

    private var entries: [CGDirectDisplayID: EDRTriggerEntry] = [:]
    private var refreshTimer: Timer?
    private var isPausedForSleep = false
    private lazy var metalDevice: MTLDevice? = MTLCreateSystemDefaultDevice()
    private lazy var commandQueue: MTLCommandQueue? = metalDevice?.makeCommandQueue()

    public init() {}

    public var activeDisplayIDs: Set<CGDirectDisplayID> {
        Set(entries.keys)
    }

    public func setBoost(enabled: Bool, intensity: Double, for displayID: CGDirectDisplayID) {
        guard enabled else {
            entries.removeValue(forKey: displayID)?.close()
            updateTimerState()
            return
        }

        guard let screen = DisplayModeService.shared.screen(for: displayID),
              screen.maximumPotentialExtendedDynamicRangeColorComponentValue > 1.0,
              let device = metalDevice,
              let queue = commandQueue else {
            entries.removeValue(forKey: displayID)?.close()
            updateTimerState()
            return
        }

        let clampedIntensity = max(0.0, min(1.0, intensity.isFinite ? intensity : 0.85))
        if let existing = entries[displayID] {
            existing.intensity = clampedIntensity
            existing.updateFrame(for: screen)
            if !isPausedForSleep {
                existing.renderFrame(maxPotentialEDR: Double(screen.maximumPotentialExtendedDynamicRangeColorComponentValue))
            }
        } else if let entry = EDRTriggerEntry(
            screen: screen,
            displayID: displayID,
            intensity: clampedIntensity,
            device: device,
            commandQueue: queue
        ) {
            entries[displayID] = entry
            if !isPausedForSleep {
                entry.renderFrame(maxPotentialEDR: Double(screen.maximumPotentialExtendedDynamicRangeColorComponentValue))
            }
        }
        updateTimerState()
    }

    public func setSleepPaused(_ paused: Bool) {
        guard isPausedForSleep != paused else { return }
        isPausedForSleep = paused
        if paused {
            stopTimer()
        } else {
            renderAllActive()
            updateTimerState()
        }
    }

    public func disableAll() {
        stopTimer()
        for entry in entries.values {
            entry.close()
        }
        entries.removeAll()
    }

    public func syncOnlineDisplays(_ onlineIDs: Set<CGDirectDisplayID>) {
        var removedAny = false
        for displayID in Array(entries.keys) {
            let screen = DisplayModeService.shared.screen(for: displayID)
            let supportsEDR = (screen?.maximumPotentialExtendedDynamicRangeColorComponentValue ?? 1.0) > 1.05
            if !onlineIDs.contains(displayID) || !supportsEDR {
                entries.removeValue(forKey: displayID)?.close()
                removedAny = true
            }
        }
        if removedAny {
            updateTimerState()
        }
    }

    private func updateTimerState() {
        if entries.isEmpty || isPausedForSleep {
            stopTimer()
            return
        }
        guard refreshTimer == nil else { return }
        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.renderAllActive()
            }
        }
        timer.tolerance = 0.08
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
    }

    private func stopTimer() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    private func renderAllActive() {
        guard !isPausedForSleep, !entries.isEmpty else { return }
        for (displayID, entry) in entries {
            guard let screen = DisplayModeService.shared.screen(for: displayID) else { continue }
            entry.updateFrame(for: screen)
            entry.renderFrame(maxPotentialEDR: Double(screen.maximumPotentialExtendedDynamicRangeColorComponentValue))
        }
    }
}
