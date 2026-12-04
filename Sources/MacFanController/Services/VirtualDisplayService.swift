import CoreGraphics
import Foundation
import ObjectiveC

public final class VirtualDisplayService: @unchecked Sendable {
    public static let shared = VirtualDisplayService()

    private let lock = NSLock()
    private var activeObjects: [UUID: ActiveVirtualEntry] = [:]
    private var activeBridges: [CGDirectDisplayID: ActiveVirtualEntry] = [:]
    private var serialGenerationByPreset: [UUID: UInt32] = [:]
    private var lastRemovedAtByPreset: [UUID: Date] = [:]

    private struct ActiveVirtualEntry {
        let displayID: CGDirectDisplayID
        var refreshRate: Double
        var width: Int
        var height: Int
        let hiDPI: Bool
        let maxPixelsWidth: Int
        let maxPixelsHeight: Int
        var registeredRates: Set<Int>
        let object: AnyObject
    }

    public init() {}

    public var isSupported: Bool {
        NSClassFromString("CGVirtualDisplay") != nil
            && NSClassFromString("CGVirtualDisplayDescriptor") != nil
            && NSClassFromString("CGVirtualDisplaySettings") != nil
            && NSClassFromString("CGVirtualDisplayMode") != nil
    }

    public func activeDisplayID(for presetID: UUID) -> CGDirectDisplayID? {
        lock.lock()
        defer { lock.unlock() }
        return activeObjects[presetID]?.displayID
    }

    public func activeRefreshRate(for presetID: UUID) -> Double? {
        lock.lock()
        defer { lock.unlock() }
        return activeObjects[presetID]?.refreshRate
    }

    public func allActiveDisplayIDs() -> Set<CGDirectDisplayID> {
        lock.lock()
        defer { lock.unlock() }
        return Set(activeObjects.values.map(\.displayID))
            .union(activeBridges.values.map(\.displayID))
    }

    public func activeBridgeDisplayID(for physicalID: CGDirectDisplayID) -> CGDirectDisplayID? {
        lock.lock()
        defer { lock.unlock() }
        return activeBridges[physicalID]?.displayID
    }

    public func allActiveBridgesByPhysicalID() -> [CGDirectDisplayID: CGDirectDisplayID] {
        lock.lock()
        defer { lock.unlock() }
        return activeBridges.mapValues(\.displayID)
    }

    /// Creates or updates a single in-place 2× HiDPI bridge `CGVirtualDisplay` for an external physical monitor.
    /// Reuses the existing `CGVirtualDisplay` via `applySettings:` whenever `maxBackingWidth × maxBackingHeight`
    /// covers the requested `logicalWidth × 2 × logicalHeight × 2`, preventing WindowServer teardown mode bugs.
    @discardableResult
    public func enableOrUpdateHiDPIBridge(
        for physicalID: CGDirectDisplayID,
        logicalWidth: Int,
        logicalHeight: Int,
        maxBackingWidth: Int,
        maxBackingHeight: Int,
        refreshRate: Double,
        name: String
    ) -> CGDirectDisplayID? {
        guard isSupported,
              let descriptorCls = NSClassFromString("CGVirtualDisplayDescriptor") as? NSObject.Type,
              let settingsCls = NSClassFromString("CGVirtualDisplaySettings") as? NSObject.Type,
              let modeCls = NSClassFromString("CGVirtualDisplayMode") as? NSObject.Type,
              let displayCls = NSClassFromString("CGVirtualDisplay") as? NSObject.Type else {
            return nil
        }

        let targetW = max(640, min(3840, logicalWidth))
        let targetH = max(480, min(2160, logicalHeight))
        let backingW = targetW * 2
        let backingH = targetH * 2
        let capW = max(backingW, min(7680, maxBackingWidth))
        let capH = max(backingH, min(4320, maxBackingHeight))
        let safeHz = max(24.0, min(240.0, refreshRate.isFinite ? refreshRate : 60.0))
        let refreshRates = Self.candidateRefreshRates(preferred: safeHz)
        let targetHzRounded = Int(round(safeHz))
        let pairs: [(width: Int, height: Int)] = [(backingW, backingH), (targetW, targetH)]

        lock.lock()
        let existingBridge = activeBridges[physicalID]
        lock.unlock()

        if let existing = existingBridge,
           backingW <= existing.maxPixelsWidth,
           backingH <= existing.maxPixelsHeight {
            let sameGeometry = (existing.width == targetW && existing.height == targetH)
            if sameGeometry && existing.registeredRates.contains(targetHzRounded) {
                _ = switchVirtualDisplayRefreshRate(existing.displayID, targetHz: safeHz, preferHiDPI: true)
                lock.lock()
                if var entry = activeBridges[physicalID], entry.displayID == existing.displayID {
                    entry.refreshRate = safeHz
                    activeBridges[physicalID] = entry
                }
                lock.unlock()
                return existing.displayID
            }

            if let updatedSettings = buildSettings(
                settingsCls: settingsCls,
                modeCls: modeCls,
                hiDPI: true,
                pairs: pairs,
                refreshRates: refreshRates
            ), applySettings(updatedSettings, to: existing.object) {
                _ = switchVirtualDisplayRefreshRate(existing.displayID, targetHz: safeHz, preferHiDPI: true)
                lock.lock()
                if var entry = activeBridges[physicalID], entry.displayID == existing.displayID {
                    entry.width = targetW
                    entry.height = targetH
                    entry.refreshRate = safeHz
                    entry.registeredRates = Set(refreshRates.map { Int(round($0)) })
                    activeBridges[physicalID] = entry
                }
                lock.unlock()
                return existing.displayID
            }
        }

        // Create fresh bridge with max backing capacity so future HiDPI resolution switches run in-place
        removeHiDPIBridge(for: physicalID)

        let bridgeKey = UUID(uuidString: String(format: "99999999-0000-0000-0000-%012X", physicalID)) ?? UUID()
        let descriptor = descriptorCls.init()
        invokeSetObject(descriptor, "setName:", "\(name) HiDPI" as NSString)
        invokeSetUInt32(descriptor, "setMaxPixelsWide:", UInt32(capW))
        invokeSetUInt32(descriptor, "setMaxPixelsHigh:", UInt32(capH))
        let mmWidth = max(120.0, Double(capW) * 25.4 / 220.0)
        let mmHeight = max(80.0, Double(capH) * 25.4 / 220.0)
        invokeSetCGSize(descriptor, "setSizeInMillimeters:", CGSize(width: mmWidth, height: mmHeight))
        invokeSetCGPoint(descriptor, "setRedPrimary:", CGPoint(x: 0.680, y: 0.320))
        invokeSetCGPoint(descriptor, "setGreenPrimary:", CGPoint(x: 0.265, y: 0.690))
        invokeSetCGPoint(descriptor, "setBluePrimary:", CGPoint(x: 0.150, y: 0.060))
        invokeSetCGPoint(descriptor, "setWhitePoint:", CGPoint(x: 0.3127, y: 0.3290))
        invokeSetUInt32(descriptor, "setVendorID:", 0x434D)
        invokeSetUInt32(descriptor, "setProductID:", UInt32((physicalID & 0xFFFF) ^ 0xB000))

        lock.lock()
        let baseSerial = Self.deterministicSerial(for: bridgeKey)
        let nextGen = (serialGenerationByPreset[bridgeKey] ?? 0) &+ 1
        serialGenerationByPreset[bridgeKey] = nextGen
        lock.unlock()
        let serialNum = (baseSerial &+ nextGen) == 0 ? 1 : (baseSerial &+ nextGen)
        invokeSetUInt32(descriptor, "setSerialNum:", serialNum)
        invokeSetObject(descriptor, "setDispatchQueue:", DispatchQueue.main)

        guard let settings = buildSettings(
            settingsCls: settingsCls,
            modeCls: modeCls,
            hiDPI: true,
            pairs: pairs,
            refreshRates: refreshRates
        ),
        let vdObj = allocInitVirtualDisplay(displayClass: displayCls, descriptor: descriptor),
        applySettings(settings, to: vdObj) else {
            return nil
        }

        let displayID = readDisplayID(from: vdObj)
        guard displayID != kCGNullDirectDisplay else { return nil }
        _ = switchVirtualDisplayRefreshRate(displayID, targetHz: safeHz, preferHiDPI: true)

        lock.lock()
        activeBridges[physicalID] = ActiveVirtualEntry(
            displayID: displayID,
            refreshRate: safeHz,
            width: targetW,
            height: targetH,
            hiDPI: true,
            maxPixelsWidth: capW,
            maxPixelsHeight: capH,
            registeredRates: Set(refreshRates.map { Int(round($0)) }),
            object: vdObj
        )
        lock.unlock()
        return displayID
    }

    public func removeHiDPIBridge(for physicalID: CGDirectDisplayID) {
        lock.lock()
        let removed = activeBridges.removeValue(forKey: physicalID)
        lock.unlock()
        _ = removed
    }

    @discardableResult
    public func ensureHiDPIBridgeMode(for physicalID: CGDirectDisplayID, width: Int, height: Int, refreshRate: Double) -> Bool {
        lock.lock()
        let bridgeID = activeBridges[physicalID]?.displayID
        lock.unlock()
        guard let bridgeID else { return false }
        let options: [CFString: Any] = [
            kCGDisplayShowDuplicateLowResolutionModes: kCFBooleanTrue as Any
        ]
        guard let cgModes = CGDisplayCopyAllDisplayModes(bridgeID, options as CFDictionary) as? [CGDisplayMode] else {
            return false
        }
        if let current = CGDisplayCopyDisplayMode(bridgeID),
           current.width == width,
           current.height == height,
           current.pixelWidth > current.width,
           abs((current.refreshRate > 0 ? current.refreshRate : 60.0) - refreshRate) < 0.6 {
            return true
        }
        let target = cgModes.first(where: {
            $0.width == width && $0.height == height && $0.pixelWidth > $0.width
                && abs(($0.refreshRate > 0 ? $0.refreshRate : 60.0) - refreshRate) < 0.6
        }) ?? cgModes.first(where: {
            $0.width == width && $0.height == height && $0.pixelWidth > $0.width
        })
        guard let target else { return false }
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success, let cfg = config else { return false }
        guard CGConfigureDisplayWithDisplayMode(cfg, bridgeID, target, nil) == .success else {
            CGCancelDisplayConfiguration(cfg)
            return false
        }
        return CGCompleteDisplayConfiguration(cfg, .permanently) == .success
    }

    @discardableResult
    public func createOrUpdateVirtualDisplay(for preset: VirtualDisplayPresetConfig) -> CGDirectDisplayID? {
        guard isSupported else { return nil }

        guard let descriptorCls = NSClassFromString("CGVirtualDisplayDescriptor") as? NSObject.Type,
              let settingsCls = NSClassFromString("CGVirtualDisplaySettings") as? NSObject.Type,
              let modeCls = NSClassFromString("CGVirtualDisplayMode") as? NSObject.Type,
              let displayCls = NSClassFromString("CGVirtualDisplay") as? NSObject.Type else {
            return nil
        }

        let maxDims = Self.maxPixelDimensions(for: preset)
        let maxW = UInt32(maxDims.width)
        let maxH = UInt32(maxDims.height)
        let candidatePairs = Self.candidateModePairs(maxWidth: Int(maxW), maxHeight: Int(maxH), hiDPI: preset.hiDPI)
        let refreshRates = Self.candidateRefreshRates(preferred: preset.refreshRate)
        let targetHzRounded = Int(round(preset.refreshRate))

        // Reuse the live CGVirtualDisplay in-place when geometry & HiDPI match.
        // Destroying and immediately recreating with the same serialNum triggers a WindowServer
        // teardown race that leaves the new displayID with 0 usable modes.
        lock.lock()
        let existingEntry = activeObjects[preset.id]
        lock.unlock()

        if let existing = existingEntry,
           existing.width == preset.width,
           existing.height == preset.height,
           existing.hiDPI == preset.hiDPI {
            if existing.registeredRates.contains(targetHzRounded) {
                _ = switchVirtualDisplayRefreshRate(existing.displayID, targetHz: preset.refreshRate, preferHiDPI: preset.hiDPI)
                lock.lock()
                if var entry = activeObjects[preset.id], entry.displayID == existing.displayID {
                    entry.refreshRate = preset.refreshRate
                    activeObjects[preset.id] = entry
                }
                lock.unlock()
                return existing.displayID
            }
            // Otherwise fall through to teardown + bumped-serial recreate so new custom refresh rates take effect cleanly
        }

        // Tear down existing instance for this preset ID before recreating cleanly
        removeVirtualDisplay(for: preset.id)

        let descriptor = descriptorCls.init()
        invokeSetObject(descriptor, "setName:", preset.name as NSString)
        invokeSetUInt32(descriptor, "setMaxPixelsWide:", maxW)
        invokeSetUInt32(descriptor, "setMaxPixelsHigh:", maxH)
        // Approximate ~160 PPI (1x) or ~220 PPI (HiDPI) physical size in mm
        let targetPPI = preset.hiDPI ? 220.0 : 140.0
        let mmWidth = max(120.0, Double(maxW) * 25.4 / targetPPI)
        let mmHeight = max(80.0, Double(maxH) * 25.4 / targetPPI)
        invokeSetCGSize(descriptor, "setSizeInMillimeters:", CGSize(width: mmWidth, height: mmHeight))
        if preset.hiDPI {
            // Display P3 CIE 1931 xy primaries
            invokeSetCGPoint(descriptor, "setRedPrimary:", CGPoint(x: 0.680, y: 0.320))
            invokeSetCGPoint(descriptor, "setGreenPrimary:", CGPoint(x: 0.265, y: 0.690))
            invokeSetCGPoint(descriptor, "setBluePrimary:", CGPoint(x: 0.150, y: 0.060))
        } else {
            // sRGB / Rec.709 CIE 1931 xy primaries
            invokeSetCGPoint(descriptor, "setRedPrimary:", CGPoint(x: 0.640, y: 0.330))
            invokeSetCGPoint(descriptor, "setGreenPrimary:", CGPoint(x: 0.300, y: 0.600))
            invokeSetCGPoint(descriptor, "setBluePrimary:", CGPoint(x: 0.150, y: 0.060))
        }
        invokeSetCGPoint(descriptor, "setWhitePoint:", CGPoint(x: 0.3127, y: 0.3290))
        invokeSetUInt32(descriptor, "setVendorID:", 0x434D) // 'CM' CoolMac
        invokeSetUInt32(descriptor, "setProductID:", UInt32((preset.width ^ (preset.height << 1)) & 0xFFFF))

        lock.lock()
        let baseSerial = Self.deterministicSerial(for: preset.id)
        let genOffset: UInt32
        if let lastRemoved = lastRemovedAtByPreset[preset.id],
           Date().timeIntervalSince(lastRemoved) < 10.0 {
            let nextGen = (serialGenerationByPreset[preset.id] ?? 0) &+ 1
            serialGenerationByPreset[preset.id] = nextGen
            genOffset = nextGen
        } else {
            genOffset = serialGenerationByPreset[preset.id] ?? 0
        }
        lock.unlock()
        let serialHash = (baseSerial &+ genOffset) == 0 ? 1 : (baseSerial &+ genOffset)
        invokeSetUInt32(descriptor, "setSerialNum:", serialHash)
        invokeSetObject(descriptor, "setDispatchQueue:", DispatchQueue.main)

        guard let settings = buildSettings(
            settingsCls: settingsCls,
            modeCls: modeCls,
            hiDPI: preset.hiDPI,
            pairs: candidatePairs,
            refreshRates: refreshRates
        ) else {
            return nil
        }

        guard let vdObj = allocInitVirtualDisplay(displayClass: displayCls, descriptor: descriptor) else {
            return nil
        }

        let applySel = NSSelectorFromString("applySettings:")
        guard let applyImp = class_getMethodImplementation(object_getClass(vdObj), applySel) else {
            return nil
        }
        typealias ApplyFn = @convention(c) (AnyObject, Selector, AnyObject) -> ObjCBool
        let applied = unsafeBitCast(applyImp, to: ApplyFn.self)(vdObj, applySel, settings).boolValue
        guard applied else { return nil }

        let idSel = NSSelectorFromString("displayID")
        guard let idImp = class_getMethodImplementation(object_getClass(vdObj), idSel) else {
            return nil
        }
        typealias IDFn = @convention(c) (AnyObject, Selector) -> CGDirectDisplayID
        let displayID = unsafeBitCast(idImp, to: IDFn.self)(vdObj, idSel)
        guard displayID != kCGNullDirectDisplay else { return nil }

        _ = switchVirtualDisplayRefreshRate(displayID, targetHz: preset.refreshRate, preferHiDPI: preset.hiDPI)

        lock.lock()
        activeObjects[preset.id] = ActiveVirtualEntry(
            displayID: displayID,
            refreshRate: preset.refreshRate,
            width: preset.width,
            height: preset.height,
            hiDPI: preset.hiDPI,
            maxPixelsWidth: Int(maxW),
            maxPixelsHeight: Int(maxH),
            registeredRates: Set(refreshRates.map { Int(round($0)) }),
            object: vdObj
        )
        lock.unlock()
        return displayID
    }

    private func applySettings(_ settings: NSObject, to vdObj: AnyObject) -> Bool {
        let applySel = NSSelectorFromString("applySettings:")
        guard let applyImp = class_getMethodImplementation(object_getClass(vdObj), applySel) else {
            return false
        }
        typealias ApplyFn = @convention(c) (AnyObject, Selector, AnyObject) -> ObjCBool
        return unsafeBitCast(applyImp, to: ApplyFn.self)(vdObj, applySel, settings).boolValue
    }

    private func readDisplayID(from vdObj: AnyObject) -> CGDirectDisplayID {
        let idSel = NSSelectorFromString("displayID")
        guard let idImp = class_getMethodImplementation(object_getClass(vdObj), idSel) else {
            return kCGNullDirectDisplay
        }
        typealias IDFn = @convention(c) (AnyObject, Selector) -> CGDirectDisplayID
        return unsafeBitCast(idImp, to: IDFn.self)(vdObj, idSel)
    }

    private func buildSettings(
        settingsCls: NSObject.Type,
        modeCls: NSObject.Type,
        hiDPI: Bool,
        pairs: [(width: Int, height: Int)],
        refreshRates: [Double]
    ) -> NSObject? {
        var modeObjects: [AnyObject] = []
        for hz in refreshRates {
            for pair in pairs {
                if let modeObj = allocInitMode(
                    modeClass: modeCls,
                    width: UInt32(pair.width),
                    height: UInt32(pair.height),
                    refreshRate: hz
                ) {
                    modeObjects.append(modeObj)
                }
            }
        }
        guard !modeObjects.isEmpty else { return nil }
        let settings = settingsCls.init()
        invokeSetUInt32(settings, "setHiDPI:", hiDPI ? 1 : 0)
        invokeSetUInt32(settings, "setRotation:", 0)
        invokeSetObject(settings, "setModes:", modeObjects as NSArray)
        return settings
    }

    @discardableResult
    private func switchVirtualDisplayRefreshRate(_ displayID: CGDirectDisplayID, targetHz: Double, preferHiDPI: Bool) -> Bool {
        let options: [CFString: Any] = [
            kCGDisplayShowDuplicateLowResolutionModes: kCFBooleanTrue as Any
        ]
        guard let cgModes = CGDisplayCopyAllDisplayModes(displayID, options as CFDictionary) as? [CGDisplayMode] else {
            return false
        }
        let current = CGDisplayCopyDisplayMode(displayID)
        let usable = cgModes.filter { $0.isUsableForDesktopGUI() }
        let chosen = usable.first(where: { m in
            guard let current else { return false }
            let mHiDPI = m.pixelWidth > m.width || m.pixelHeight > m.height
            let cHiDPI = current.pixelWidth > current.width || current.pixelHeight > current.height
            return m.width == current.width
                && m.height == current.height
                && mHiDPI == cHiDPI
                && abs((m.refreshRate > 0 ? m.refreshRate : 60.0) - targetHz) < 0.6
        }) ?? usable.first(where: { m in
            let mHiDPI = m.pixelWidth > m.width || m.pixelHeight > m.height
            return mHiDPI == preferHiDPI && abs((m.refreshRate > 0 ? m.refreshRate : 60.0) - targetHz) < 0.6
        }) ?? usable.first(where: { m in
            abs((m.refreshRate > 0 ? m.refreshRate : 60.0) - targetHz) < 0.6
        })
        guard let chosen else { return false }
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success, let cfg = config else { return false }
        guard CGConfigureDisplayWithDisplayMode(cfg, displayID, chosen, nil) == .success else {
            CGCancelDisplayConfiguration(cfg)
            return false
        }
        return CGCompleteDisplayConfiguration(cfg, .permanently) == .success
    }

    public func removeVirtualDisplay(for presetID: UUID) {
        lock.lock()
        let removed = activeObjects.removeValue(forKey: presetID)
        if removed != nil {
            lastRemovedAtByPreset[presetID] = Date()
        }
        lock.unlock()
        _ = removed
    }

    public func removeAllVirtualDisplays() {
        let now = Date()
        lock.lock()
        let all = activeObjects
        let allBridges = activeBridges
        for key in all.keys {
            lastRemovedAtByPreset[key] = now
        }
        activeObjects.removeAll()
        activeBridges.removeAll()
        lock.unlock()
        _ = (all, allBridges)
    }

    public static func maxPixelDimensions(for preset: VirtualDisplayPresetConfig) -> (width: Int, height: Int) {
        let baseW = max(640, min(7680, preset.width))
        let baseH = max(480, min(4320, preset.height))
        guard preset.hiDPI else {
            return (baseW, baseH)
        }
        // Double logical dimensions for 2x Retina backing unless already >= 4K UHD (prevents 8K 7680x4320 VRAM bloat)
        let scaledW = baseW < 3840 ? baseW * 2 : baseW
        let scaledH = baseH < 2160 ? baseH * 2 : baseH
        return (min(7680, scaledW), min(4320, scaledH))
    }

    public static func deterministicSerial(for id: UUID) -> UInt32 {
        var hash: UInt32 = 2166136261
        for byte in id.uuidString.utf8 {
            hash ^= UInt32(byte)
            hash &*= 16777619
        }
        return hash == 0 ? 1 : hash
    }

    public static func candidateRefreshRates(preferred: Double) -> [Double] {
        let safePreferred = max(24.0, min(240.0, preferred.isFinite ? preferred : 60.0))
        let raw = [safePreferred, 144.0, 120.0, 60.0]
        var seen = Set<Int>()
        return raw.filter { seen.insert(Int(round($0))).inserted }
    }

    public static func candidateModePairs(maxWidth: Int, maxHeight: Int, hiDPI: Bool) -> [(width: Int, height: Int)] {
        var pairs: [(width: Int, height: Int)] = [(maxWidth, maxHeight)]
        if hiDPI {
            let aspect = Double(maxWidth) / Double(max(1, maxHeight))
            if abs(aspect - (16.0 / 9.0)) < 0.05 {
                // Clean 16:9 backing pairs for crisp HiDPI (2560x1440, 2048x1152, 1920x1080, 1600x900, 1280x720)
                let standard16by9: [(Int, Int)] = [
                    (4096, 2304),
                    (3840, 2160),
                    (3200, 1800),
                    (2560, 1440),
                    (1920, 1080)
                ]
                for (w, h) in standard16by9 where w <= maxWidth && h <= maxHeight {
                    pairs.append((w, h))
                }
            } else if abs(aspect - (16.0 / 10.0)) < 0.05 {
                let standard16by10: [(Int, Int)] = [
                    (3840, 2400),
                    (3360, 2100),
                    (2880, 1800),
                    (2560, 1600)
                ]
                for (w, h) in standard16by10 where w <= maxWidth && h <= maxHeight {
                    pairs.append((w, h))
                }
            }

            let halfW = maxWidth / 2
            let halfH = maxHeight / 2
            if halfW >= 640 && halfH >= 480 {
                pairs.append((halfW, halfH))
            }
            let twoThirdsW = ((maxWidth * 2) / 3) & ~1
            let twoThirdsH = ((maxHeight * 2) / 3) & ~1
            if twoThirdsW >= 640 && twoThirdsH >= 480 {
                pairs.append((twoThirdsW, twoThirdsH))
            }
        }
        var seen = Set<String>()
        return pairs.filter { seen.insert("\($0.width)x\($0.height)").inserted }
    }

    // MARK: - ObjC Runtime Helpers

    private func allocInitMode(modeClass: NSObject.Type, width: UInt32, height: UInt32, refreshRate: Double) -> AnyObject? {
        let allocSel = NSSelectorFromString("alloc")
        guard let rawAlloc = (modeClass as AnyObject).perform(allocSel) else { return nil }
        let initSel = NSSelectorFromString("initWithWidth:height:refreshRate:")
        guard let imp = class_getMethodImplementation(modeClass, initSel) else {
            _ = rawAlloc.takeRetainedValue()
            return nil
        }
        typealias InitFn = @convention(c) (UnsafeMutableRawPointer, Selector, UInt32, UInt32, Double) -> UnsafeMutableRawPointer?
        let selfPtr = rawAlloc.toOpaque()
        guard let outPtr = unsafeBitCast(imp, to: InitFn.self)(selfPtr, initSel, width, height, refreshRate) else {
            return nil
        }
        return Unmanaged<AnyObject>.fromOpaque(outPtr).takeRetainedValue()
    }

    private func allocInitVirtualDisplay(displayClass: NSObject.Type, descriptor: AnyObject) -> AnyObject? {
        let allocSel = NSSelectorFromString("alloc")
        guard let rawAlloc = (displayClass as AnyObject).perform(allocSel) else { return nil }
        let initSel = NSSelectorFromString("initWithDescriptor:")
        guard let imp = class_getMethodImplementation(displayClass, initSel) else {
            _ = rawAlloc.takeRetainedValue()
            return nil
        }
        typealias InitFn = @convention(c) (UnsafeMutableRawPointer, Selector, AnyObject) -> UnsafeMutableRawPointer?
        let selfPtr = rawAlloc.toOpaque()
        guard let outPtr = unsafeBitCast(imp, to: InitFn.self)(selfPtr, initSel, descriptor) else {
            return nil
        }
        return Unmanaged<AnyObject>.fromOpaque(outPtr).takeRetainedValue()
    }

    private func invokeSetUInt32(_ obj: AnyObject, _ selectorName: String, _ value: UInt32) {
        let sel = NSSelectorFromString(selectorName)
        guard let imp = class_getMethodImplementation(object_getClass(obj), sel) else { return }
        typealias Fn = @convention(c) (AnyObject, Selector, UInt32) -> Void
        unsafeBitCast(imp, to: Fn.self)(obj, sel, value)
    }

    private func invokeSetCGSize(_ obj: AnyObject, _ selectorName: String, _ value: CGSize) {
        let sel = NSSelectorFromString(selectorName)
        guard let imp = class_getMethodImplementation(object_getClass(obj), sel) else { return }
        typealias Fn = @convention(c) (AnyObject, Selector, CGSize) -> Void
        unsafeBitCast(imp, to: Fn.self)(obj, sel, value)
    }

    private func invokeSetCGPoint(_ obj: AnyObject, _ selectorName: String, _ value: CGPoint) {
        let sel = NSSelectorFromString(selectorName)
        guard let imp = class_getMethodImplementation(object_getClass(obj), sel) else { return }
        typealias Fn = @convention(c) (AnyObject, Selector, CGPoint) -> Void
        unsafeBitCast(imp, to: Fn.self)(obj, sel, value)
    }

    private func invokeSetObject(_ obj: AnyObject, _ selectorName: String, _ value: AnyObject) {
        let sel = NSSelectorFromString(selectorName)
        guard let imp = class_getMethodImplementation(object_getClass(obj), sel) else { return }
        typealias Fn = @convention(c) (AnyObject, Selector, AnyObject) -> Void
        unsafeBitCast(imp, to: Fn.self)(obj, sel, value)
    }
}
