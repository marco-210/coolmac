import AppKit
import CoreGraphics
import Foundation
import Observation

@MainActor
public protocol DisplayControlBackend: AnyObject {
    var isVirtualDisplaySupported: Bool { get }
    func fetchDisplays(
        savedSettings: [String: DisplayPerScreenSettings],
        activeVirtualIDs: Set<CGDirectDisplayID>,
        queryDDC: Bool,
        onDDCUpdate: @escaping @MainActor (CGDirectDisplayID, Int?, Int?, Int?, Bool?, UInt16?) -> Void
    ) -> [ManagedDisplayInfo]
    func setNativeBrightness(_ brightness: Double, for displayID: CGDirectDisplayID) -> Bool
    func writeDDC(_ vcp: DDCVCPCode, value: UInt16, for displayID: CGDirectDisplayID)
    func applyMode(_ mode: DisplayModeDescriptor, to displayID: CGDirectDisplayID) -> Bool
    func setMirroring(displayID: CGDirectDisplayID, masterID: CGDirectDisplayID?) -> Bool
    func setMainDisplay(_ displayID: CGDirectDisplayID) -> Bool
    func applyGamma(_ settings: DisplayPerScreenSettings, to displayID: CGDirectDisplayID) -> Bool
    func restoreAllColorTables()
    func setXDRBoost(enabled: Bool, intensity: Double, for displayID: CGDirectDisplayID)
    func disableAllXDRBoosts()
    func setXDRSleepPaused(_ paused: Bool)
    func enableVirtualDisplay(_ preset: VirtualDisplayPresetConfig) -> CGDirectDisplayID?
    func disableVirtualDisplay(presetID: UUID)
    func disableAllVirtualDisplays()
    func activeVirtualDisplayID(for presetID: UUID) -> CGDirectDisplayID?
    func allActiveVirtualDisplayIDs() -> Set<CGDirectDisplayID>
}

@MainActor
public final class LiveDisplayControlBackend: DisplayControlBackend {
    private let ddc = DisplayDDCService.shared
    private let modes = DisplayModeService.shared
    private let virtualSvc = VirtualDisplayService.shared
    private let xdrSvc = XDRBrightnessBoostService.shared

    public init() {}

    public var isVirtualDisplaySupported: Bool {
        virtualSvc.isSupported
    }

    public func fetchDisplays(
        savedSettings: [String: DisplayPerScreenSettings],
        activeVirtualIDs: Set<CGDirectDisplayID>,
        queryDDC: Bool,
        onDDCUpdate: @escaping @MainActor (CGDirectDisplayID, Int?, Int?, Int?, Bool?, UInt16?) -> Void
    ) -> [ManagedDisplayInfo] {
        let onlineIDs = modes.onlineDisplayIDs()
        xdrSvc.syncOnlineDisplays(Set(onlineIDs))
        let externalIDs = onlineIDs.filter { CGDisplayIsBuiltin($0) == 0 && !activeVirtualIDs.contains($0) }
        let ddcSupportedIDs = ddc.refreshExternalDDCEndpoints(for: externalIDs)

        var list: [ManagedDisplayInfo] = []
        for id in onlineIDs {
            let isBuiltIn = CGDisplayIsBuiltin(id) != 0
            let isMain = CGDisplayIsMain(id) != 0
            let isVirtual = activeVirtualIDs.contains(id)
            let mirrorRaw = CGDisplayMirrorsDisplay(id)
            let mirrorMaster: CGDirectDisplayID? = (mirrorRaw != kCGNullDirectDisplay && mirrorRaw != id) ? mirrorRaw : nil

            let screen = modes.screen(for: id)
            let name = screen?.localizedName
                ?? (isBuiltIn ? "Built-in Display" : (isVirtual ? "Virtual Display" : "External Display \(id)"))
            let vendor = CGDisplayVendorNumber(id)
            let model = CGDisplayModelNumber(id)
            let serial = CGDisplaySerialNumber(id)

            let currentMode = modes.currentModeDescriptor(for: id)
            let lw = currentMode?.logicalWidth ?? Int(CGDisplayPixelsWide(id))
            let lh = currentMode?.logicalHeight ?? Int(CGDisplayPixelsHigh(id))
            let pw = currentMode?.pixelWidth ?? Int(CGDisplayPixelsWide(id))
            let ph = currentMode?.pixelHeight ?? Int(CGDisplayPixelsHigh(id))
            let hz = currentMode?.refreshRate ?? 60.0
            let isHiDPI = currentMode?.isHiDPI ?? ((screen?.backingScaleFactor ?? 1.0) > 1.5)
            let scale = screen?.backingScaleFactor ?? (isHiDPI ? 2.0 : 1.0)
            let rotation = Int(CGDisplayRotation(id))

            let supportsDDC = !isBuiltIn && !isVirtual && ddcSupportedIDs.contains(id)
            let supportsNative = !isVirtual && (isBuiltIn || !supportsDDC) && ddc.supportsNativeBrightness(displayID: id)
            let nativeVal = supportsNative ? ddc.getNativeBrightness(displayID: id) : nil

            let currentEDR = Double(screen?.maximumExtendedDynamicRangeColorComponentValue ?? 1.0)
            let maxEDR = Double(screen?.maximumPotentialExtendedDynamicRangeColorComponentValue ?? 1.0)
            let supportsXDR = maxEDR > 1.05

            let sig = "\(vendor)-\(model)-\(serial)-\(name)"
            let saved = savedSettings[sig] ?? DisplayPerScreenSettings()
            let resOptions = modes.allResolutionOptions(for: id)

            let info = ManagedDisplayInfo(
                id: id,
                name: name,
                vendorID: vendor,
                modelID: model,
                serialNumber: serial,
                isBuiltIn: isBuiltIn,
                isMain: isMain,
                isVirtual: isVirtual,
                mirrorMasterID: mirrorMaster,
                logicalWidth: lw,
                logicalHeight: lh,
                pixelWidth: pw,
                pixelHeight: ph,
                refreshRate: hz,
                isHiDPI: isHiDPI,
                backingScaleFactor: scale,
                rotationDegrees: rotation,
                supportsNativeBrightness: supportsNative,
                supportsDDC: supportsDDC,
                supportsXDRBoost: supportsXDR,
                currentEDRHeadroom: currentEDR,
                maxPotentialEDRHeadroom: maxEDR,
                nativeBrightness: nativeVal,
                softwareBrightness: saved.softwareBrightness,
                colorWarmth: saved.colorWarmth,
                xdrBoostEnabled: supportsXDR ? saved.xdrBoostEnabled : false,
                xdrBoostIntensity: saved.xdrBoostIntensity,
                resolutionOptions: resOptions
            )
            list.append(info)

            if queryDDC && supportsDDC {
                ddc.readDDCSnapshot(for: id) { b, c, v, m, inp in
                    Task { @MainActor in
                        onDDCUpdate(id, b, c, v, m, inp)
                    }
                }
            }
        }
        return list
    }

    public func setNativeBrightness(_ brightness: Double, for displayID: CGDirectDisplayID) -> Bool {
        ddc.setNativeBrightness(brightness, for: displayID)
    }

    public func writeDDC(_ vcp: DDCVCPCode, value: UInt16, for displayID: CGDirectDisplayID) {
        switch vcp {
        case .brightness, .contrast, .audioVolume:
            ddc.writeVCPNormalizedPercent(vcp, percent: Int(value), for: displayID)
        case .audioMute, .inputSource:
            ddc.writeVCP(vcp, value: value, for: displayID)
        }
    }

    public func applyMode(_ mode: DisplayModeDescriptor, to displayID: CGDirectDisplayID) -> Bool {
        modes.applyDisplayMode(mode, to: displayID)
    }

    public func setMirroring(displayID: CGDirectDisplayID, masterID: CGDirectDisplayID?) -> Bool {
        modes.setMirroring(displayID: displayID, masterDisplayID: masterID)
    }

    public func setMainDisplay(_ displayID: CGDirectDisplayID) -> Bool {
        modes.setMainDisplay(displayID)
    }

    public func applyGamma(_ settings: DisplayPerScreenSettings, to displayID: CGDirectDisplayID) -> Bool {
        modes.applyGammaSettings(settings, to: displayID)
    }

    public func restoreAllColorTables() {
        modes.restoreAllColorSyncTables()
    }

    public func setXDRBoost(enabled: Bool, intensity: Double, for displayID: CGDirectDisplayID) {
        xdrSvc.setBoost(enabled: enabled, intensity: intensity, for: displayID)
    }

    public func disableAllXDRBoosts() {
        xdrSvc.disableAll()
    }

    public func setXDRSleepPaused(_ paused: Bool) {
        xdrSvc.setSleepPaused(paused)
    }

    public func enableVirtualDisplay(_ preset: VirtualDisplayPresetConfig) -> CGDirectDisplayID? {
        virtualSvc.createOrUpdateVirtualDisplay(for: preset)
    }

    public func disableVirtualDisplay(presetID: UUID) {
        virtualSvc.removeVirtualDisplay(for: presetID)
    }

    public func disableAllVirtualDisplays() {
        virtualSvc.removeAllVirtualDisplays()
    }

    public func activeVirtualDisplayID(for presetID: UUID) -> CGDirectDisplayID? {
        virtualSvc.activeDisplayID(for: presetID)
    }

    public func allActiveVirtualDisplayIDs() -> Set<CGDirectDisplayID> {
        virtualSvc.allActiveDisplayIDs()
    }
}

@MainActor
@Observable
public final class DisplayControlManager {
    public static let shared = DisplayControlManager()

    public var displays: [ManagedDisplayInfo] = []
    public var selectedDisplayID: CGDirectDisplayID? = nil
    public var virtualPresets: [VirtualDisplayPresetConfig] = []
    public var isRefreshing: Bool = false
    public var lastStatusMessage: String? = nil

    private var perScreenSettings: [String: DisplayPerScreenSettings] = [:]
    private var ddcWriteGeneration: [String: Int] = [:]
    private var appliedColorOnDiscoveryKeys: Set<String> = []
    private let userDefaults: UserDefaults
    private let settingsKey = "com.coolmac.displaySettings.v1"
    private let virtualPresetsKey = "com.coolmac.virtualDisplayPresets.v1"
    private let backend: DisplayControlBackend
    private var screenParamsObserver: NSObjectProtocol?
    private var hasCleanedUp = false

    public var isVirtualDisplaySupported: Bool {
        backend.isVirtualDisplaySupported
    }

    public var selectedDisplay: ManagedDisplayInfo? {
        if let id = selectedDisplayID, let found = displays.first(where: { $0.id == id }) {
            return found
        }
        return displays.first
    }

    public init(
        backend: DisplayControlBackend? = nil,
        userDefaults: UserDefaults = .standard,
        observeSystemNotifications: Bool = true,
        autoLoadDisplays: Bool = true
    ) {
        self.backend = backend ?? LiveDisplayControlBackend()
        self.userDefaults = userDefaults
        loadPersistedState()
        if observeSystemNotifications {
            screenParamsObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.refreshDisplays(queryDDC: false)
                }
            }
        }
        if autoLoadDisplays {
            refreshDisplays(queryDDC: false)
        }
    }

    private func loadPersistedState() {
        if let data = userDefaults.data(forKey: settingsKey),
           let decoded = try? JSONDecoder().decode([String: DisplayPerScreenSettings].self, from: data) {
            perScreenSettings = decoded
        }
        if let vData = userDefaults.data(forKey: virtualPresetsKey),
           let decodedPresets = try? JSONDecoder().decode([VirtualDisplayPresetConfig].self, from: vData),
           !decodedPresets.isEmpty {
            // Reset runtime enabled flags on cold start so stale phantom displays aren't claimed active
            virtualPresets = decodedPresets.map { preset in
                var copy = preset
                copy.isEnabled = false
                return copy
            }
        } else {
            virtualPresets = VirtualDisplayPresetConfig.defaultPresets()
        }
    }

    private func persistPerScreenSettings() {
        if let data = try? JSONEncoder().encode(perScreenSettings) {
            userDefaults.set(data, forKey: settingsKey)
        }
    }

    private func persistVirtualPresets() {
        if let data = try? JSONEncoder().encode(virtualPresets) {
            userDefaults.set(data, forKey: virtualPresetsKey)
        }
    }

    @MainActor
    private final class SyncDDCBuffer {
        var didFinishFetch = false
        var updates: [(CGDirectDisplayID, Int?, Int?, Int?, Bool?, UInt16?)] = []
    }

    private func generationKey(displayID: CGDirectDisplayID, vcp: DDCVCPCode) -> String {
        "\(displayID)-\(vcp.rawValue)"
    }

    private func bumpDDCGeneration(displayID: CGDirectDisplayID, vcp: DDCVCPCode) {
        let key = generationKey(displayID: displayID, vcp: vcp)
        ddcWriteGeneration[key, default: 0] &+= 1
    }

    public func refreshDisplays(queryDDC: Bool = true) {
        isRefreshing = true
        let previousByID = Dictionary(uniqueKeysWithValues: displays.map { ($0.id, $0) })
        let activeVirtualIDs = backend.allActiveVirtualDisplayIDs()
        let snapshotGenerations = ddcWriteGeneration

        let buffer = SyncDDCBuffer()

        var updated = backend.fetchDisplays(
            savedSettings: perScreenSettings,
            activeVirtualIDs: activeVirtualIDs,
            queryDDC: queryDDC
        ) { [weak self] id, b, c, v, m, inp in
            if !buffer.didFinishFetch {
                buffer.updates.append((id, b, c, v, m, inp))
                return
            }
            guard let self else { return }
            self.applyDDCUpdate(
                id: id,
                brightness: b,
                contrast: c,
                volume: v,
                muted: m,
                input: inp,
                snapshotGenerations: snapshotGenerations
            )
        }

        // Preserve any previously fetched DDC metrics until async refresh completes
        for i in updated.indices {
            if let prev = previousByID[updated[i].id] {
                if updated[i].ddcBrightness == nil { updated[i].ddcBrightness = prev.ddcBrightness }
                if updated[i].ddcContrast == nil { updated[i].ddcContrast = prev.ddcContrast }
                if updated[i].ddcVolume == nil { updated[i].ddcVolume = prev.ddcVolume }
                if !queryDDC { updated[i].ddcMuted = prev.ddcMuted }
                if updated[i].ddcInputSource == nil { updated[i].ddcInputSource = prev.ddcInputSource }
            }
        }

        displays = updated
        buffer.didFinishFetch = true
        for item in buffer.updates {
            applyDDCUpdate(
                id: item.0,
                brightness: item.1,
                contrast: item.2,
                volume: item.3,
                muted: item.4,
                input: item.5,
                snapshotGenerations: snapshotGenerations
            )
        }

        // Prune disconnected screens so re-plugging reapplies persisted color/XDR adjustments
        let currentKeys = Set(displays.map(\.persistenceKey))
        appliedColorOnDiscoveryKeys = appliedColorOnDiscoveryKeys.intersection(currentKeys)

        if !hasCleanedUp {
            for display in displays where !appliedColorOnDiscoveryKeys.contains(display.persistenceKey) {
                appliedColorOnDiscoveryKeys.insert(display.persistenceKey)
                let settings = DisplayPerScreenSettings(
                    softwareBrightness: display.softwareBrightness,
                    colorWarmth: display.colorWarmth,
                    xdrBoostEnabled: display.xdrBoostEnabled,
                    xdrBoostIntensity: display.xdrBoostIntensity
                )
                if !settings.isColorTableNeutral {
                    if display.xdrBoostEnabled && display.supportsXDRBoost {
                        backend.setXDRBoost(enabled: true, intensity: display.xdrBoostIntensity, for: display.id)
                    }
                    _ = backend.applyGamma(settings, to: display.id)
                }
            }
        }

        // Reconcile virtual mirror source metadata with live CoreGraphics mirror state
        var presetsChanged = false
        for i in virtualPresets.indices {
            if let sourceID = virtualPresets[i].mirrorSourceDisplayID {
                let virtID = backend.activeVirtualDisplayID(for: virtualPresets[i].id)
                let stillMirrored = virtID != nil && displays.contains(where: { $0.id == sourceID && $0.mirrorMasterID == virtID })
                if !virtualPresets[i].isEnabled || !stillMirrored {
                    virtualPresets[i].mirrorSourceDisplayID = nil
                    presetsChanged = true
                }
            }
        }
        if presetsChanged {
            persistVirtualPresets()
        }

        if let sel = selectedDisplayID, displays.contains(where: { $0.id == sel }) {
            // Keep existing selection
        } else {
            selectedDisplayID = displays.first?.id
        }
        isRefreshing = false
    }

    private func applyDDCUpdate(
        id: CGDirectDisplayID,
        brightness: Int?,
        contrast: Int?,
        volume: Int?,
        muted: Bool?,
        input: UInt16?,
        snapshotGenerations: [String: Int]
    ) {
        guard let idx = displays.firstIndex(where: { $0.id == id }) else { return }
        if let brightness,
           ddcWriteGeneration[generationKey(displayID: id, vcp: .brightness)] == snapshotGenerations[generationKey(displayID: id, vcp: .brightness)] {
            displays[idx].ddcBrightness = max(0, min(100, brightness))
        }
        if let contrast,
           ddcWriteGeneration[generationKey(displayID: id, vcp: .contrast)] == snapshotGenerations[generationKey(displayID: id, vcp: .contrast)] {
            displays[idx].ddcContrast = max(0, min(100, contrast))
        }
        if let volume,
           ddcWriteGeneration[generationKey(displayID: id, vcp: .audioVolume)] == snapshotGenerations[generationKey(displayID: id, vcp: .audioVolume)] {
            displays[idx].ddcVolume = max(0, min(100, volume))
        }
        if let muted,
           ddcWriteGeneration[generationKey(displayID: id, vcp: .audioMute)] == snapshotGenerations[generationKey(displayID: id, vcp: .audioMute)] {
            displays[idx].ddcMuted = muted
        }
        if let input,
           ddcWriteGeneration[generationKey(displayID: id, vcp: .inputSource)] == snapshotGenerations[generationKey(displayID: id, vcp: .inputSource)] {
            displays[idx].ddcInputSource = input
        }
    }

    public func setNativeBrightness(_ value: Double, for displayID: CGDirectDisplayID) {
        let clamped = max(0.0, min(1.0, value.isFinite ? value : 0.5))
        if let idx = displays.firstIndex(where: { $0.id == displayID }) {
            displays[idx].nativeBrightness = clamped
        }
        _ = backend.setNativeBrightness(clamped, for: displayID)
    }

    public func setDDCBrightness(_ value: Int, for displayID: CGDirectDisplayID) {
        let clamped = max(0, min(100, value))
        bumpDDCGeneration(displayID: displayID, vcp: .brightness)
        if let idx = displays.firstIndex(where: { $0.id == displayID }) {
            displays[idx].ddcBrightness = clamped
        }
        backend.writeDDC(.brightness, value: UInt16(clamped), for: displayID)
    }

    public func setDDCContrast(_ value: Int, for displayID: CGDirectDisplayID) {
        let clamped = max(0, min(100, value))
        bumpDDCGeneration(displayID: displayID, vcp: .contrast)
        if let idx = displays.firstIndex(where: { $0.id == displayID }) {
            displays[idx].ddcContrast = clamped
        }
        backend.writeDDC(.contrast, value: UInt16(clamped), for: displayID)
    }

    public func setDDCVolume(_ value: Int, for displayID: CGDirectDisplayID) {
        let clamped = max(0, min(100, value))
        bumpDDCGeneration(displayID: displayID, vcp: .audioVolume)
        if let idx = displays.firstIndex(where: { $0.id == displayID }) {
            displays[idx].ddcVolume = clamped
            if clamped > 0 { displays[idx].ddcMuted = false }
        }
        backend.writeDDC(.audioVolume, value: UInt16(clamped), for: displayID)
    }

    public func toggleDDCMute(for displayID: CGDirectDisplayID) {
        guard let idx = displays.firstIndex(where: { $0.id == displayID }) else { return }
        let nextMuted = !displays[idx].ddcMuted
        bumpDDCGeneration(displayID: displayID, vcp: .audioMute)
        displays[idx].ddcMuted = nextMuted
        backend.writeDDC(.audioMute, value: nextMuted ? 1 : 2, for: displayID)
    }

    public func setDDCInputSource(_ source: DisplayInputSource, for displayID: CGDirectDisplayID) {
        bumpDDCGeneration(displayID: displayID, vcp: .inputSource)
        if let idx = displays.firstIndex(where: { $0.id == displayID }) {
            displays[idx].ddcInputSource = source.rawValue
        }
        backend.writeDDC(.inputSource, value: source.rawValue, for: displayID)
    }

    public func setSoftwareBrightness(_ value: Double, for displayID: CGDirectDisplayID) {
        let clamped = max(0.25, min(1.0, value.isFinite ? value : 1.0))
        guard let idx = displays.firstIndex(where: { $0.id == displayID }) else { return }
        displays[idx].softwareBrightness = clamped
        applyAndSaveColorState(at: idx)
    }

    public func setColorWarmth(_ value: Double, for displayID: CGDirectDisplayID) {
        let clamped = max(0.0, min(1.0, value.isFinite ? value : 0.0))
        guard let idx = displays.firstIndex(where: { $0.id == displayID }) else { return }
        displays[idx].colorWarmth = clamped
        applyAndSaveColorState(at: idx)
    }

    public func setXDRBoost(enabled: Bool, intensity: Double? = nil, for displayID: CGDirectDisplayID) {
        guard let idx = displays.firstIndex(where: { $0.id == displayID }) else { return }
        guard displays[idx].supportsXDRBoost else { return }
        displays[idx].xdrBoostEnabled = enabled
        if let intensity {
            displays[idx].xdrBoostIntensity = max(0.0, min(1.0, intensity.isFinite ? intensity : 0.85))
        }
        let targetIntensity = displays[idx].xdrBoostIntensity
        backend.setXDRBoost(enabled: enabled, intensity: targetIntensity, for: displayID)
        applyAndSaveColorState(at: idx)
    }

    public func resetColorAdjustments(for displayID: CGDirectDisplayID) {
        guard let idx = displays.firstIndex(where: { $0.id == displayID }) else { return }
        displays[idx].softwareBrightness = 1.0
        displays[idx].colorWarmth = 0.0
        displays[idx].xdrBoostEnabled = false
        backend.setXDRBoost(enabled: false, intensity: displays[idx].xdrBoostIntensity, for: displayID)
        applyAndSaveColorState(at: idx)
        if displays.allSatisfy({ $0.softwareBrightness >= 0.999 && $0.colorWarmth <= 0.001 && !$0.xdrBoostEnabled }) {
            backend.restoreAllColorTables()
        }
    }

    private func applyAndSaveColorState(at idx: Int) {
        let display = displays[idx]
        let settings = DisplayPerScreenSettings(
            softwareBrightness: display.softwareBrightness,
            colorWarmth: display.colorWarmth,
            xdrBoostEnabled: display.xdrBoostEnabled,
            xdrBoostIntensity: display.xdrBoostIntensity
        )
        perScreenSettings[display.persistenceKey] = settings
        persistPerScreenSettings()

        if displays.allSatisfy({ $0.softwareBrightness >= 0.999 && $0.colorWarmth <= 0.001 && !$0.xdrBoostEnabled }) {
            backend.restoreAllColorTables()
        } else {
            _ = backend.applyGamma(settings, to: display.id)
        }
    }

    @discardableResult
    public func applyResolutionMode(_ mode: DisplayModeDescriptor, to displayID: CGDirectDisplayID) -> Bool {
        let ok = backend.applyMode(mode, to: displayID)
        if ok {
            lastStatusMessage = "Switched display to \(mode.resolutionLabel) @ \(mode.refreshRateLabel)\(mode.isHiDPI ? " (HiDPI)" : "")"
            refreshDisplays(queryDDC: false)
        } else {
            lastStatusMessage = "Could not switch display mode to \(mode.resolutionLabel)"
        }
        return ok
    }

    @discardableResult
    public func setMainDisplay(_ displayID: CGDirectDisplayID) -> Bool {
        let ok = backend.setMainDisplay(displayID)
        if ok {
            lastStatusMessage = "Updated primary main display"
            refreshDisplays(queryDDC: false)
        } else {
            lastStatusMessage = "Could not set primary main display"
        }
        return ok
    }

    @discardableResult
    public func setMirroring(displayID: CGDirectDisplayID, masterID: CGDirectDisplayID?) -> Bool {
        let ok = backend.setMirroring(displayID: displayID, masterID: masterID)
        if ok {
            if masterID == nil {
                var changed = false
                for i in virtualPresets.indices where virtualPresets[i].mirrorSourceDisplayID == displayID {
                    virtualPresets[i].mirrorSourceDisplayID = nil
                    changed = true
                }
                if changed { persistVirtualPresets() }
            }
            lastStatusMessage = masterID == nil ? "Extended display desktop" : "Enabled display mirroring"
            refreshDisplays(queryDDC: false)
        } else {
            lastStatusMessage = "Could not update display mirroring configuration"
        }
        return ok
    }

    // MARK: - Virtual & Dummy Displays (BetterDisplay / BetterDummy)

    public func activeVirtualDisplayID(for presetID: UUID) -> CGDirectDisplayID? {
        backend.activeVirtualDisplayID(for: presetID)
    }

    @discardableResult
    public func toggleVirtualDisplay(_ presetID: UUID) -> Bool {
        guard let idx = virtualPresets.firstIndex(where: { $0.id == presetID }) else { return false }
        let nextEnabled = !virtualPresets[idx].isEnabled
        if nextEnabled {
            guard let createdID = backend.enableVirtualDisplay(virtualPresets[idx]) else {
                lastStatusMessage = "Virtual display creation is unavailable on this system"
                return false
            }
            virtualPresets[idx].isEnabled = true
            persistVirtualPresets()
            refreshDisplays(queryDDC: false)
            selectedDisplayID = createdID
            lastStatusMessage = "Connected virtual display “\(virtualPresets[idx].name)”"
            return true
        } else {
            backend.disableVirtualDisplay(presetID: presetID)
            virtualPresets[idx].isEnabled = false
            virtualPresets[idx].mirrorSourceDisplayID = nil
            persistVirtualPresets()
            refreshDisplays(queryDDC: false)
            lastStatusMessage = "Disconnected virtual display “\(virtualPresets[idx].name)”"
            return true
        }
    }

    @discardableResult
    public func mirrorPhysicalDisplayToVirtual(physicalID: CGDirectDisplayID, virtualPresetID: UUID) -> Bool {
        guard let idx = virtualPresets.firstIndex(where: { $0.id == virtualPresetID }) else { return false }
        var didCreateVirtual = false
        let virtualDisplayID: CGDirectDisplayID
        if let existingID = backend.activeVirtualDisplayID(for: virtualPresetID) {
            virtualDisplayID = existingID
            if !virtualPresets[idx].isEnabled {
                virtualPresets[idx].isEnabled = true
                didCreateVirtual = true
            }
        } else if let createdID = backend.enableVirtualDisplay(virtualPresets[idx]) {
            virtualPresets[idx].isEnabled = true
            virtualDisplayID = createdID
            didCreateVirtual = true
        } else {
            lastStatusMessage = "Virtual display creation is unavailable on this system"
            return false
        }

        // Mirror the physical display onto the virtual HiDPI display so macOS renders crisp HiDPI scaling on the physical monitor
        let ok = backend.setMirroring(displayID: physicalID, masterID: virtualDisplayID)
        if ok {
            virtualPresets[idx].mirrorSourceDisplayID = physicalID
            persistVirtualPresets()
            refreshDisplays(queryDDC: false)
            lastStatusMessage = "Mirrored physical monitor onto virtual HiDPI screen"
        } else {
            if didCreateVirtual {
                persistVirtualPresets()
                refreshDisplays(queryDDC: false)
                lastStatusMessage = "Connected virtual display “\(virtualPresets[idx].name)”, but mirroring failed"
            } else {
                lastStatusMessage = "Could not update display mirroring configuration"
            }
        }
        return ok
    }

    public func addCustomVirtualDisplay(name: String, width: Int, height: Int, hiDPI: Bool, refreshRate: Double = 60.0) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let config = VirtualDisplayPresetConfig(
            name: trimmed.isEmpty ? "Virtual \(width)×\(height)" : trimmed,
            width: width,
            height: height,
            refreshRate: refreshRate,
            hiDPI: hiDPI,
            isEnabled: false,
            isBuiltin: false
        )
        virtualPresets.append(config)
        persistVirtualPresets()
    }

    public func deleteCustomVirtualDisplay(_ presetID: UUID) {
        guard let idx = virtualPresets.firstIndex(where: { $0.id == presetID }),
              !virtualPresets[idx].isBuiltin else { return }
        if virtualPresets[idx].isEnabled {
            backend.disableVirtualDisplay(presetID: presetID)
        }
        virtualPresets.remove(at: idx)
        persistVirtualPresets()
        refreshDisplays(queryDDC: false)
    }

    // MARK: - Lifecycle & Sleep Handling

    public func handleScreenSleep(_ sleeping: Bool) {
        backend.setXDRSleepPaused(sleeping)
    }

    public func cleanupOnTermination() {
        guard !hasCleanedUp else { return }
        hasCleanedUp = true
        if let obs = screenParamsObserver {
            NotificationCenter.default.removeObserver(obs)
            screenParamsObserver = nil
        }
        backend.disableAllXDRBoosts()
        backend.restoreAllColorTables()
        backend.disableAllVirtualDisplays()
    }
}
