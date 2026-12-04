import CoreGraphics
import Foundation
import IOKit

public final class DisplayDDCService: @unchecked Sendable {
    public static let shared = DisplayDDCService()

    private typealias DisplayServicesCanChangeFn = @convention(c) (CGDirectDisplayID) -> Bool
    private typealias DisplayServicesGetFn = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias DisplayServicesSetFn = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private typealias IOAVServiceRef = CFTypeRef
    private typealias IOAVServiceCreateFn = @convention(c) (CFAllocator?, io_service_t) -> Unmanaged<IOAVServiceRef>?
    private typealias IOAVServiceReadI2CFn = @convention(c) (IOAVServiceRef, UInt32, UInt32, UnsafeMutablePointer<UInt8>, UInt32) -> IOReturn
    private typealias IOAVServiceWriteI2CFn = @convention(c) (IOAVServiceRef, UInt32, UInt32, UnsafeMutablePointer<UInt8>, UInt32) -> IOReturn

    private let lock = NSLock()
    private let ddcQueue = DispatchQueue(label: "com.coolmac.display.ddc", qos: .userInitiated)

    private var dsHandle: UnsafeMutableRawPointer?
    private var dsCanChangeBrightness: DisplayServicesCanChangeFn?
    private var dsGetBrightness: DisplayServicesGetFn?
    private var dsSetBrightness: DisplayServicesSetFn?

    private var ioKitHandle: UnsafeMutableRawPointer?
    private var avCreateWithService: IOAVServiceCreateFn?
    private var avReadI2C: IOAVServiceReadI2CFn?
    private var avWriteI2C: IOAVServiceWriteI2CFn?

    private struct AVEndpoint {
        let service: IOAVServiceRef
        let edid: ParsedEDIDInfo?
    }

    private var cachedEndpoints: [CGDirectDisplayID: IOAVServiceRef] = [:]
    private var cachedExternalDisplayIDs: [CGDirectDisplayID] = []
    private var hasCachedEndpoints: Bool = false
    private var cachedMaxValues: [String: Int] = [:]
    private var pendingWrites: [String: DispatchWorkItem] = [:]

    public init() {
        loadDynamicSymbols()
    }

    deinit {
        if let dsHandle { dlclose(dsHandle) }
        if let ioKitHandle { dlclose(ioKitHandle) }
    }

    private func loadDynamicSymbols() {
        if let ds = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY) {
            dsHandle = ds
            if let sym = dlsym(ds, "DisplayServicesCanChangeBrightness") {
                dsCanChangeBrightness = unsafeBitCast(sym, to: DisplayServicesCanChangeFn.self)
            }
            if let sym = dlsym(ds, "DisplayServicesGetBrightness") {
                dsGetBrightness = unsafeBitCast(sym, to: DisplayServicesGetFn.self)
            }
            if let sym = dlsym(ds, "DisplayServicesSetBrightness") {
                dsSetBrightness = unsafeBitCast(sym, to: DisplayServicesSetFn.self)
            }
        }

        if let iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY) {
            ioKitHandle = iokit
            if let sym = dlsym(iokit, "IOAVServiceCreateWithService") {
                avCreateWithService = unsafeBitCast(sym, to: IOAVServiceCreateFn.self)
            }
            if let sym = dlsym(iokit, "IOAVServiceReadI2C") {
                avReadI2C = unsafeBitCast(sym, to: IOAVServiceReadI2CFn.self)
            }
            if let sym = dlsym(iokit, "IOAVServiceWriteI2C") {
                avWriteI2C = unsafeBitCast(sym, to: IOAVServiceWriteI2CFn.self)
            }
        }
    }

    // MARK: - Native Apple / Built-In Display Brightness (DisplayServices)

    public func supportsNativeBrightness(displayID: CGDirectDisplayID) -> Bool {
        guard let fn = dsCanChangeBrightness else {
            return CGDisplayIsBuiltin(displayID) != 0 && dsGetBrightness != nil
        }
        if fn(displayID) {
            return true
        }
        var probe: Float = 0
        if let getFn = dsGetBrightness, getFn(displayID, &probe) == 0 {
            return CGDisplayIsBuiltin(displayID) != 0
        }
        return false
    }

    public func getNativeBrightness(displayID: CGDirectDisplayID) -> Double? {
        guard let fn = dsGetBrightness else { return nil }
        var level: Float = 0.0
        let status = fn(displayID, &level)
        guard status == 0, level.isFinite else { return nil }
        return Double(max(0.0, min(1.0, level)))
    }

    @discardableResult
    public func setNativeBrightness(_ brightness: Double, for displayID: CGDirectDisplayID) -> Bool {
        guard let fn = dsSetBrightness else { return false }
        let clamped = Float(max(0.0, min(1.0, brightness.isFinite ? brightness : 0.5)))
        return fn(displayID, clamped) == 0
    }

    // MARK: - Apple Silicon DDC/CI over IOAVService (DCPAVServiceProxy)

    public var isIOAVServiceAvailable: Bool {
        avCreateWithService != nil && avReadI2C != nil && avWriteI2C != nil
    }

    public func invalidateEndpointCache() {
        lock.lock()
        cachedEndpoints.removeAll()
        cachedExternalDisplayIDs.removeAll()
        hasCachedEndpoints = false
        cachedMaxValues.removeAll()
        lock.unlock()
    }

    public func refreshExternalDDCEndpoints(for externalDisplayIDs: [CGDirectDisplayID]) -> Set<CGDirectDisplayID> {
        guard isIOAVServiceAvailable else {
            invalidateEndpointCache()
            return []
        }

        let sortedIDs = externalDisplayIDs.sorted()
        lock.lock()
        if hasCachedEndpoints && cachedExternalDisplayIDs == sortedIDs {
            let keys = Set(cachedEndpoints.keys)
            lock.unlock()
            return keys
        }
        lock.unlock()

        let endpoints = discoverExternalAVEndpoints()
        var matched: [CGDirectDisplayID: IOAVServiceRef] = [:]
        var unmatchedDisplays: [CGDirectDisplayID] = []
        var usedEndpointIndices = Set<Int>()

        // Pass 1: exact vendor + model + non-zero serial
        for displayID in externalDisplayIDs {
            let vendor = CGDisplayVendorNumber(displayID)
            let model = CGDisplayModelNumber(displayID)
            let serial = CGDisplaySerialNumber(displayID)

            if serial != 0,
               let idx = endpoints.enumerated().first(where: { idx, ep in
                   guard !usedEndpointIndices.contains(idx), let edid = ep.edid else { return false }
                   return edid.vendorID == vendor && edid.modelID == model && edid.serialNumber == serial
               })?.offset {
                usedEndpointIndices.insert(idx)
                matched[displayID] = endpoints[idx].service
            } else {
                unmatchedDisplays.append(displayID)
            }
        }

        // Pass 2: vendor + model (handles monitors where EDID serial byte field is 0 or macOS synthesized serial)
        var stillUnmatched: [CGDirectDisplayID] = []
        for displayID in unmatchedDisplays {
            let vendor = CGDisplayVendorNumber(displayID)
            let model = CGDisplayModelNumber(displayID)
            if let idx = endpoints.enumerated().first(where: { idx, ep in
                guard !usedEndpointIndices.contains(idx), let edid = ep.edid else { return false }
                return edid.vendorID == vendor && edid.modelID == model
            })?.offset {
                usedEndpointIndices.insert(idx)
                matched[displayID] = endpoints[idx].service
            } else {
                stillUnmatched.append(displayID)
            }
        }

        // Pass 3: single-display fallback when EDID read didn't match metadata
        if stillUnmatched.count == 1,
           let remainingIdx = (0..<endpoints.count).first(where: { !usedEndpointIndices.contains($0) }) {
            matched[stillUnmatched[0]] = endpoints[remainingIdx].service
        }

        lock.lock()
        cachedEndpoints = matched
        cachedExternalDisplayIDs = externalDisplayIDs.sorted()
        hasCachedEndpoints = true
        lock.unlock()

        return Set(matched.keys)
    }

    private func discoverExternalAVEndpoints() -> [AVEndpoint] {
        guard let createSvc = avCreateWithService, let readI2C = avReadI2C else { return [] }
        let matching = IOServiceMatching("DCPAVServiceProxy")
        var iter: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iter) == KERN_SUCCESS else {
            return []
        }
        defer { IOObjectRelease(iter) }

        var results: [AVEndpoint] = []
        var svc = IOIteratorNext(iter)
        while svc != 0 {
            defer {
                IOObjectRelease(svc)
                svc = IOIteratorNext(iter)
            }

            var propsRef: Unmanaged<CFMutableDictionary>?
            IORegistryEntryCreateCFProperties(svc, &propsRef, kCFAllocatorDefault, 0)
            let dict = (propsRef?.takeRetainedValue() as? [String: Any]) ?? [:]
            if let location = dict["Location"] as? String, location == "Embedded" {
                continue
            }
            guard let avService = createSvc(kCFAllocatorDefault, svc)?.takeRetainedValue() else { continue }

            var edidBytes = [UInt8](repeating: 0, count: 128)
            let kr = edidBytes.withUnsafeMutableBufferPointer { buf -> IOReturn in
                guard let base = buf.baseAddress else { return kIOReturnBadArgument }
                return readI2C(avService, DDCPacketCodec.edidAddress, 0x00, base, 128)
            }
            let parsed = (kr == KERN_SUCCESS) ? EDIDParser.parse(edidBytes) : nil
            results.append(AVEndpoint(service: avService, edid: parsed))
        }
        return results
    }

    private func endpoint(for displayID: CGDirectDisplayID) -> IOAVServiceRef? {
        lock.lock()
        let ep = cachedEndpoints[displayID]
        lock.unlock()
        return ep
    }

    public func readVCP(
        _ vcp: DDCVCPCode,
        for displayID: CGDirectDisplayID,
        completion: @escaping @Sendable (DDCReadResult?) -> Void
    ) {
        ddcQueue.async { [weak self] in
            let res = self?.readVCPSync(vcp, for: displayID)
            DispatchQueue.main.async {
                completion(res)
            }
        }
    }

    public func readDDCSnapshot(
        for displayID: CGDirectDisplayID,
        completion: @escaping @Sendable (_ brightness: Int?, _ contrast: Int?, _ volume: Int?, _ muted: Bool?, _ input: UInt16?) -> Void
    ) {
        ddcQueue.async { [weak self] in
            guard let self else {
                DispatchQueue.main.async { completion(nil, nil, nil, nil, nil) }
                return
            }
            let b = self.readVCPSync(.brightness, for: displayID).map {
                Int(round(Double($0.currentValue) / Double(max(1, $0.maxValue)) * 100.0))
            }
            let c = self.readVCPSync(.contrast, for: displayID).map {
                Int(round(Double($0.currentValue) / Double(max(1, $0.maxValue)) * 100.0))
            }
            let v = self.readVCPSync(.audioVolume, for: displayID).map {
                Int(round(Double($0.currentValue) / Double(max(1, $0.maxValue)) * 100.0))
            }
            let m = self.readVCPSync(.audioMute, for: displayID).map { $0.currentValue == 1 }
            let inp = self.readVCPSync(.inputSource, for: displayID).map { UInt16(clamping: $0.currentValue) }
            DispatchQueue.main.async {
                completion(b, c, v, m, inp)
            }
        }
    }

    private func readVCPSync(_ vcp: DDCVCPCode, for displayID: CGDirectDisplayID) -> DDCReadResult? {
        guard let avService = endpoint(for: displayID),
              let writeI2C = avWriteI2C,
              let readI2C = avReadI2C else {
            return nil
        }

        for attempt in 0..<2 {
            var send = DDCPacketCodec.buildGetVCPPacket(vcp: vcp.rawValue)
            let wKr = send.withUnsafeMutableBufferPointer { buf -> IOReturn in
                guard let base = buf.baseAddress else { return kIOReturnBadArgument }
                return writeI2C(avService, DDCPacketCodec.chipAddress, DDCPacketCodec.dataAddress, base, UInt32(buf.count))
            }
            guard wKr == KERN_SUCCESS else {
                usleep(20_000)
                continue
            }

            usleep(attempt == 0 ? 40_000 : 60_000)

            var reply = [UInt8](repeating: 0, count: 11)
            let rKr = reply.withUnsafeMutableBufferPointer { buf -> IOReturn in
                guard let base = buf.baseAddress else { return kIOReturnBadArgument }
                return readI2C(avService, DDCPacketCodec.chipAddress, DDCPacketCodec.dataAddress, base, UInt32(buf.count))
            }
            if rKr == KERN_SUCCESS, let parsed = DDCPacketCodec.parseGetVCPReply(reply, expectedVCP: vcp.rawValue) {
                // Many monitor firmwares return maxValue == 0xFFFF with result == 0x00 when a VCP (e.g. audio) is unsupported
                if vcp != .inputSource && (parsed.maxValue >= 0xFFFF || parsed.maxValue <= 0) {
                    return nil
                }
                if parsed.maxValue > 0 && parsed.maxValue < 0xFFFF {
                    let key = "\(displayID)-\(vcp.rawValue)"
                    lock.lock()
                    cachedMaxValues[key] = parsed.maxValue
                    lock.unlock()
                }
                return parsed
            }
        }
        return nil
    }

    public func writeVCPNormalizedPercent(
        _ vcp: DDCVCPCode,
        percent: Int,
        for displayID: CGDirectDisplayID,
        debounce: TimeInterval = 0.06,
        completion: (@Sendable (Bool) -> Void)? = nil
    ) {
        let clampedPct = max(0, min(100, percent))
        let key = "\(displayID)-\(vcp.rawValue)"
        lock.lock()
        let maxVal = cachedMaxValues[key] ?? 100
        lock.unlock()
        let scaled = UInt16(max(0, min(maxVal, Int(round(Double(clampedPct) / 100.0 * Double(maxVal))))))
        writeVCP(vcp, value: scaled, for: displayID, debounce: debounce, completion: completion)
    }

    public func writeVCP(
        _ vcp: DDCVCPCode,
        value: UInt16,
        for displayID: CGDirectDisplayID,
        debounce: TimeInterval = 0.06,
        completion: (@Sendable (Bool) -> Void)? = nil
    ) {
        let key = "\(displayID)-\(vcp.rawValue)"
        lock.lock()
        pendingWrites[key]?.cancel()
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let ok = self.writeVCPSync(vcp, value: value, for: displayID)
            if let completion {
                DispatchQueue.main.async { completion(ok) }
            }
        }
        pendingWrites[key] = item
        lock.unlock()

        ddcQueue.asyncAfter(deadline: .now() + max(0.0, debounce), execute: item)
    }

    private func writeVCPSync(_ vcp: DDCVCPCode, value: UInt16, for displayID: CGDirectDisplayID) -> Bool {
        guard let avService = endpoint(for: displayID),
              let writeI2C = avWriteI2C else {
            return false
        }

        var send = DDCPacketCodec.buildSetVCPPacket(vcp: vcp.rawValue, value: value)
        for _ in 0..<2 {
            let kr = send.withUnsafeMutableBufferPointer { buf -> IOReturn in
                guard let base = buf.baseAddress else { return kIOReturnBadArgument }
                return writeI2C(avService, DDCPacketCodec.chipAddress, DDCPacketCodec.dataAddress, base, UInt32(buf.count))
            }
            if kr == KERN_SUCCESS {
                usleep(25_000)
                return true
            }
            usleep(20_000)
        }
        return false
    }
}
