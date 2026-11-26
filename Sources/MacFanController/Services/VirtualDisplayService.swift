import CoreGraphics
import Foundation
import ObjectiveC

public final class VirtualDisplayService: @unchecked Sendable {
    public static let shared = VirtualDisplayService()

    private let lock = NSLock()
    private var activeObjects: [UUID: (displayID: CGDirectDisplayID, object: AnyObject)] = [:]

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

    public func allActiveDisplayIDs() -> Set<CGDirectDisplayID> {
        lock.lock()
        defer { lock.unlock() }
        return Set(activeObjects.values.map(\.displayID))
    }

    @discardableResult
    public func createOrUpdateVirtualDisplay(for preset: VirtualDisplayPresetConfig) -> CGDirectDisplayID? {
        guard isSupported else { return nil }

        // Tear down existing instance for this preset ID before recreating cleanly
        removeVirtualDisplay(for: preset.id)

        guard let descriptorCls = NSClassFromString("CGVirtualDisplayDescriptor") as? NSObject.Type,
              let settingsCls = NSClassFromString("CGVirtualDisplaySettings") as? NSObject.Type,
              let modeCls = NSClassFromString("CGVirtualDisplayMode") as? NSObject.Type,
              let displayCls = NSClassFromString("CGVirtualDisplay") as? NSObject.Type else {
            return nil
        }

        let maxDims = Self.maxPixelDimensions(for: preset)
        let maxW = UInt32(maxDims.width)
        let maxH = UInt32(maxDims.height)

        let descriptor = descriptorCls.init()
        invokeSetObject(descriptor, "setName:", preset.name as NSString)
        invokeSetUInt32(descriptor, "setMaxPixelsWide:", maxW)
        invokeSetUInt32(descriptor, "setMaxPixelsHigh:", maxH)
        // Approximate ~160 PPI (1x) or ~220 PPI (HiDPI) physical size in mm
        let targetPPI = preset.hiDPI ? 220.0 : 140.0
        let mmWidth = max(120.0, Double(maxW) * 25.4 / targetPPI)
        let mmHeight = max(80.0, Double(maxH) * 25.4 / targetPPI)
        invokeSetCGSize(descriptor, "setSizeInMillimeters:", CGSize(width: mmWidth, height: mmHeight))
        invokeSetUInt32(descriptor, "setVendorID:", 0x434D) // 'CM' CoolMac
        invokeSetUInt32(descriptor, "setProductID:", UInt32((preset.width ^ (preset.height << 1)) & 0xFFFF))
        let serialHash = Self.deterministicSerial(for: preset.id)
        invokeSetUInt32(descriptor, "setSerialNum:", serialHash)
        invokeSetObject(descriptor, "setDispatchQueue:", DispatchQueue.main)

        var modeObjects: [AnyObject] = []
        let candidatePairs = Self.candidateModePairs(maxWidth: Int(maxW), maxHeight: Int(maxH), hiDPI: preset.hiDPI)
        for pair in candidatePairs {
            if let modeObj = allocInitMode(
                modeClass: modeCls,
                width: UInt32(pair.width),
                height: UInt32(pair.height),
                refreshRate: preset.refreshRate
            ) {
                modeObjects.append(modeObj)
            }
        }
        guard !modeObjects.isEmpty else { return nil }

        let settings = settingsCls.init()
        invokeSetUInt32(settings, "setHiDPI:", preset.hiDPI ? 1 : 0)
        invokeSetObject(settings, "setModes:", modeObjects as NSArray)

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

        lock.lock()
        activeObjects[preset.id] = (displayID: displayID, object: vdObj)
        lock.unlock()
        return displayID
    }

    public func removeVirtualDisplay(for presetID: UUID) {
        lock.lock()
        let removed = activeObjects.removeValue(forKey: presetID)
        lock.unlock()
        _ = removed
    }

    public func removeAllVirtualDisplays() {
        lock.lock()
        let all = activeObjects
        activeObjects.removeAll()
        lock.unlock()
        _ = all
    }

    public static func maxPixelDimensions(for preset: VirtualDisplayPresetConfig) -> (width: Int, height: Int) {
        let baseW = max(640, min(7680, preset.width))
        let baseH = max(480, min(4320, preset.height))
        guard preset.hiDPI else {
            return (baseW, baseH)
        }
        // Double logical dimensions for 2x Retina backing unless already > 4K UHD
        let scaledW = baseW <= 3840 ? baseW * 2 : baseW
        let scaledH = baseH <= 2160 ? baseH * 2 : baseH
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

    public static func candidateModePairs(maxWidth: Int, maxHeight: Int, hiDPI: Bool) -> [(width: Int, height: Int)] {
        var pairs: [(width: Int, height: Int)] = [(maxWidth, maxHeight)]
        if hiDPI {
            let halfW = maxWidth / 2
            let halfH = maxHeight / 2
            if halfW >= 640 && halfH >= 480 {
                pairs.append((halfW, halfH))
            }
            let twoThirdsW = (maxWidth * 2) / 3
            let twoThirdsH = (maxHeight * 2) / 3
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

    private func invokeSetObject(_ obj: AnyObject, _ selectorName: String, _ value: AnyObject) {
        let sel = NSSelectorFromString(selectorName)
        guard let imp = class_getMethodImplementation(object_getClass(obj), sel) else { return }
        typealias Fn = @convention(c) (AnyObject, Selector, AnyObject) -> Void
        unsafeBitCast(imp, to: Fn.self)(obj, sel, value)
    }
}
