import AppKit
import CoreGraphics
import Foundation

public final class DisplayModeService: @unchecked Sendable {
    public static let shared = DisplayModeService()

    public init() {}

    public func onlineDisplayIDs() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        var ids = [CGDirectDisplayID](repeating: 0, count: 32)
        let err = CGGetOnlineDisplayList(32, &ids, &count)
        guard err == .success else { return [] }
        return Array(ids.prefix(Int(count)))
    }

    public func screen(for displayID: CGDirectDisplayID) -> NSScreen? {
        NSScreen.screens.first { screen in
            (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == displayID
        }
    }

    public func currentModeDescriptor(for displayID: CGDirectDisplayID) -> DisplayModeDescriptor? {
        guard let mode = CGDisplayCopyDisplayMode(displayID) else { return nil }
        return Self.descriptor(from: mode)
    }

    public func allResolutionOptions(for displayID: CGDirectDisplayID) -> [DisplayResolutionOption] {
        let options: [CFString: Any] = [
            kCGDisplayShowDuplicateLowResolutionModes: kCFBooleanTrue as Any
        ]
        guard let cgModes = CGDisplayCopyAllDisplayModes(displayID, options as CFDictionary) as? [CGDisplayMode] else {
            return []
        }

        let descriptors = cgModes
            .filter { $0.isUsableForDesktopGUI() }
            .map { Self.descriptor(from: $0) }

        return Self.groupResolutionOptions(from: descriptors)
    }

    public static func groupResolutionOptions(from descriptors: [DisplayModeDescriptor]) -> [DisplayResolutionOption] {
        struct GroupKey: Hashable {
            let logicalWidth: Int
            let logicalHeight: Int
            let isHiDPI: Bool
        }

        var grouped: [GroupKey: [DisplayModeDescriptor]] = [:]
        for desc in descriptors {
            let key = GroupKey(
                logicalWidth: desc.logicalWidth,
                logicalHeight: desc.logicalHeight,
                isHiDPI: desc.isHiDPI
            )
            var list = grouped[key] ?? []
            let roundedHz = Int(round(desc.refreshRate))
            if !list.contains(where: { Int(round($0.refreshRate)) == roundedHz && $0.pixelWidth == desc.pixelWidth }) {
                list.append(desc)
            }
            grouped[key] = list
        }

        let options = grouped.map { key, modes -> DisplayResolutionOption in
            let maxPxW = modes.map(\.pixelWidth).max() ?? key.logicalWidth
            let maxPxH = modes.map(\.pixelHeight).max() ?? key.logicalHeight
            return DisplayResolutionOption(
                logicalWidth: key.logicalWidth,
                logicalHeight: key.logicalHeight,
                pixelWidth: maxPxW,
                pixelHeight: maxPxH,
                isHiDPI: key.isHiDPI,
                modes: modes
            )
        }

        return options.sorted { a, b in
            if a.logicalWidth != b.logicalWidth {
                return a.logicalWidth > b.logicalWidth
            }
            if a.logicalHeight != b.logicalHeight {
                return a.logicalHeight > b.logicalHeight
            }
            if a.isHiDPI != b.isHiDPI {
                return a.isHiDPI && !b.isHiDPI
            }
            return a.pixelWidth > b.pixelWidth
        }
    }

    private static func descriptor(from mode: CGDisplayMode) -> DisplayModeDescriptor {
        let lw = mode.width
        let lh = mode.height
        let pw = mode.pixelWidth
        let ph = mode.pixelHeight
        let isHiDPI = pw > lw || ph > lh
        let hz = mode.refreshRate > 0 ? mode.refreshRate : 60.0
        return DisplayModeDescriptor(
            modeNumber: mode.ioDisplayModeID,
            logicalWidth: lw,
            logicalHeight: lh,
            pixelWidth: pw,
            pixelHeight: ph,
            refreshRate: hz,
            isHiDPI: isHiDPI,
            isUsableForDesktopGUI: mode.isUsableForDesktopGUI()
        )
    }

    @discardableResult
    public func applyDisplayMode(_ target: DisplayModeDescriptor, to displayID: CGDirectDisplayID) -> Bool {
        let options: [CFString: Any] = [
            kCGDisplayShowDuplicateLowResolutionModes: kCFBooleanTrue as Any
        ]
        guard let cgModes = CGDisplayCopyAllDisplayModes(displayID, options as CFDictionary) as? [CGDisplayMode] else {
            return false
        }

        let match = cgModes.first { mode in
            mode.ioDisplayModeID == target.modeNumber
                && mode.width == target.logicalWidth
                && mode.height == target.logicalHeight
                && mode.pixelWidth == target.pixelWidth
                && mode.pixelHeight == target.pixelHeight
        } ?? cgModes.first { mode in
            mode.width == target.logicalWidth
                && mode.height == target.logicalHeight
                && mode.pixelWidth == target.pixelWidth
                && mode.pixelHeight == target.pixelHeight
                && abs((mode.refreshRate > 0 ? mode.refreshRate : 60.0) - target.refreshRate) < 0.6
        } ?? cgModes.first { mode in
            target.modeNumber > 0 && mode.ioDisplayModeID == target.modeNumber
        }

        guard let chosenMode = match else { return false }

        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success, let cfg = config else {
            return false
        }
        let cfgErr = CGConfigureDisplayWithDisplayMode(cfg, displayID, chosenMode, nil)
        guard cfgErr == .success else {
            CGCancelDisplayConfiguration(cfg)
            return false
        }
        return CGCompleteDisplayConfiguration(cfg, .permanently) == .success
    }

    @discardableResult
    public func setMirroring(displayID: CGDirectDisplayID, masterDisplayID: CGDirectDisplayID?) -> Bool {
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success, let cfg = config else {
            return false
        }
        let master = masterDisplayID ?? kCGNullDirectDisplay
        let err = CGConfigureDisplayMirrorOfDisplay(cfg, displayID, master)
        guard err == .success else {
            CGCancelDisplayConfiguration(cfg)
            return false
        }
        return CGCompleteDisplayConfiguration(cfg, .permanently) == .success
    }

    @discardableResult
    public func setMainDisplay(_ targetDisplayID: CGDirectDisplayID) -> Bool {
        let ids = onlineDisplayIDs()
        guard ids.contains(targetDisplayID) else { return false }
        guard CGDisplayMirrorsDisplay(targetDisplayID) == kCGNullDirectDisplay else { return false }
        let targetBounds = CGDisplayBounds(targetDisplayID)
        let dx = Int32(-round(targetBounds.origin.x))
        let dy = Int32(-round(targetBounds.origin.y))
        guard dx != 0 || dy != 0 else { return true }

        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success, let cfg = config else {
            return false
        }
        for id in ids {
            if CGDisplayMirrorsDisplay(id) != kCGNullDirectDisplay { continue }
            let bounds = CGDisplayBounds(id)
            let nx = Int32(round(bounds.origin.x)) + dx
            let ny = Int32(round(bounds.origin.y)) + dy
            let err = CGConfigureDisplayOrigin(cfg, id, nx, ny)
            if err != .success {
                CGCancelDisplayConfiguration(cfg)
                return false
            }
        }
        return CGCompleteDisplayConfiguration(cfg, .permanently) == .success
    }

    @discardableResult
    public func applyGammaSettings(_ settings: DisplayPerScreenSettings, to displayID: CGDirectDisplayID) -> Bool {
        if settings.isColorTableNeutral {
            // Note: CGDisplayRestoreColorSyncSettings restores all displays; only apply neutral linear identity
            // or restore if no other display has custom gamma. For single-display safety we write unity ramp
            // when another display might hold custom LUT, and restore ColorSync when all displays are neutral.
            let tables = DisplayGammaMath.makeTables(
                softwareBrightness: 1.0,
                colorWarmth: 0.0,
                xdrCompensation: 1.0
            )
            return tables.red.withUnsafeBufferPointer { rBuf in
                tables.green.withUnsafeBufferPointer { gBuf in
                    tables.blue.withUnsafeBufferPointer { bBuf in
                        CGSetDisplayTransferByTable(
                            displayID,
                            UInt32(tables.red.count),
                            rBuf.baseAddress!,
                            gBuf.baseAddress!,
                            bBuf.baseAddress!
                        ) == .success
                    }
                }
            }
        }

        let xdrGain: Double = settings.xdrBoostGain
        let tables = DisplayGammaMath.makeTables(
            softwareBrightness: settings.softwareBrightness,
            colorWarmth: settings.colorWarmth,
            xdrCompensation: xdrGain
        )
        return tables.red.withUnsafeBufferPointer { rBuf in
            tables.green.withUnsafeBufferPointer { gBuf in
                tables.blue.withUnsafeBufferPointer { bBuf in
                    CGSetDisplayTransferByTable(
                        displayID,
                        UInt32(tables.red.count),
                        rBuf.baseAddress!,
                        gBuf.baseAddress!,
                        bBuf.baseAddress!
                    ) == .success
                }
            }
        }
    }

    public func restoreAllColorSyncTables() {
        CGDisplayRestoreColorSyncSettings()
    }

    public func currentGammaTableTopRed(for displayID: CGDirectDisplayID) -> Float? {
        var r = [CGGammaValue](repeating: 0, count: 256)
        var g = [CGGammaValue](repeating: 0, count: 256)
        var b = [CGGammaValue](repeating: 0, count: 256)
        var count: UInt32 = 0
        guard CGGetDisplayTransferByTable(displayID, 256, &r, &g, &b, &count) == .success,
              count > 0 else {
            return nil
        }
        return r[Int(count) - 1]
    }
}
