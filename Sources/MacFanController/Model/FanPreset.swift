import Foundation

public enum BuiltinPresetType: String, Codable, CaseIterable, Sendable {
    case auto = "Auto (System)"
    case silent = "Silent"
    case balanced = "Balanced"
    case turbo = "Turbo"
    case max = "Max (Full Blast)"

    public var iconName: String {
        switch self {
        case .auto:
            return "apple.logo"
        case .silent:
            return "leaf.fill"
        case .balanced:
            return "gauge.with.dots.needle.50percent"
        case .turbo:
            return "bolt.fill"
        case .max:
            return "wind"
        }
    }

    public var subtitle: String {
        switch self {
        case .auto:
            return "Apple Native SMC Thermal Control"
        case .silent:
            return "Quiet fan profile up to 85°C"
        case .balanced:
            return "Linear ramp 45°C–80°C"
        case .turbo:
            return "Aggressive cooling ramp to 85% at 65°C"
        case .max:
            return "100% Duty cycle (Hardware Max)"
        }
    }
}

public struct CurveControlPoint: Identifiable, Codable, Sendable, Equatable {
    public var id: UUID
    public var temperature: Double
    public var rpmPercentage: Double

    public init(id: UUID = UUID(), temperature: Double, rpmPercentage: Double) {
        self.id = id
        let safeTemp = temperature.isFinite ? temperature : 45.0
        let safePct = rpmPercentage.isFinite ? rpmPercentage : 50.0
        self.temperature = max(20.0, min(105.0, safeTemp))
        self.rpmPercentage = max(0.0, min(100.0, safePct))
    }

    private enum CodingKeys: String, CodingKey {
        case id, temperature, rpmPercentage
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id = try container.decode(UUID.self, forKey: .id)
        let temp = try container.decode(Double.self, forKey: .temperature)
        let pct = try container.decode(Double.self, forKey: .rpmPercentage)
        self.init(id: id, temperature: temp, rpmPercentage: pct)
    }
}

public enum TargetSensorBinding: String, Codable, CaseIterable, Sendable {
    case cpuAverage = "CPU Average"
    case gpuPeak = "GPU Peak"
    case ane = "Neural Engine (ANE)"

    public var iconName: String {
        switch self {
        case .cpuAverage:
            return "cpu"
        case .gpuPeak:
            return "display"
        case .ane:
            return "brain"
        }
    }
}

public struct CustomCurvePreset: Identifiable, Codable, Sendable, Equatable {
    public var id: UUID
    public var name: String
    public var sensorBinding: TargetSensorBinding
    public var controlPoints: [CurveControlPoint]
    public var isLinked: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        sensorBinding: TargetSensorBinding = .cpuAverage,
        controlPoints: [CurveControlPoint] = [
            CurveControlPoint(temperature: 40.0, rpmPercentage: 15.0),
            CurveControlPoint(temperature: 60.0, rpmPercentage: 45.0),
            CurveControlPoint(temperature: 75.0, rpmPercentage: 75.0),
            CurveControlPoint(temperature: 90.0, rpmPercentage: 100.0)
        ],
        isLinked: Bool = true
    ) {
        self.id = id
        self.name = name
        self.sensorBinding = sensorBinding
        self.controlPoints = controlPoints.sorted { $0.temperature < $1.temperature }
        self.isLinked = isLinked
    }

    public func targetPercentage(for temperature: Double) -> Double {
        guard !controlPoints.isEmpty, temperature.isFinite else { return 0.0 }
        let sorted = controlPoints.sorted { $0.temperature < $1.temperature }

        if temperature <= sorted.first!.temperature {
            return max(0.0, min(100.0, sorted.first!.rpmPercentage))
        }
        if temperature >= sorted.last!.temperature {
            return max(0.0, min(100.0, sorted.last!.rpmPercentage))
        }

        for i in 0..<(sorted.count - 1) {
            let p0 = sorted[i]
            let p1 = sorted[i + 1]
            if temperature >= p0.temperature && temperature <= p1.temperature {
                let span = p1.temperature - p0.temperature
                guard span > 0.001 else { return max(0.0, min(100.0, p0.rpmPercentage)) }
                let progress = (temperature - p0.temperature) / span
                let interpolated = p0.rpmPercentage + progress * (p1.rpmPercentage - p0.rpmPercentage)
                return max(0.0, min(100.0, interpolated))
            }
        }
        return max(0.0, min(100.0, sorted.last!.rpmPercentage))
    }
}

public enum ActivePresetSelection: Codable, Sendable, Equatable, Hashable {
    case builtin(BuiltinPresetType)
    case custom(UUID)
    case manualFixed

    public var title: String {
        switch self {
        case .builtin(let type):
            return type.rawValue
        case .custom:
            return "Custom Curve"
        case .manualFixed:
            return "Manual RPM"
        }
    }
}

public struct PowerSourceAutomationSettings: Codable, Sendable, Equatable {
    public var isEnabled: Bool
    public var pluggedInSelection: ActivePresetSelection
    public var batterySelection: ActivePresetSelection

    public init(
        isEnabled: Bool = false,
        pluggedInSelection: ActivePresetSelection = .builtin(.max),
        batterySelection: ActivePresetSelection = .builtin(.auto)
    ) {
        self.isEnabled = isEnabled
        self.pluggedInSelection = pluggedInSelection
        self.batterySelection = batterySelection
    }
}

public final class FanPresetManager: @unchecked Sendable {
    public static let shared = FanPresetManager()

    private let userDefaults: UserDefaults
    private let userDefaultsKey = "com.coolmac.customPresets.v1"
    private let activePresetKey = "com.coolmac.activePreset.v1"
    private let manualRPMKey = "com.coolmac.manualRPM.v1"
    private let menuBarDisplayKey = "com.coolmac.menuBarDisplay.v1"
    private let powerAutomationKey = "com.coolmac.powerAutomation.v1"

    private var _customPresets: [CustomCurvePreset] = []
    private var _activeSelection: ActivePresetSelection = .builtin(.auto)
    private var _savedManualRPM: [Int: Float] = [:]
    private var _menuBarSettings: MenuBarDisplaySettings = MenuBarDisplaySettings()
    private var _powerAutomation: PowerSourceAutomationSettings = PowerSourceAutomationSettings()

    private let lock = NSLock()

    public var customPresets: [CustomCurvePreset] {
        lock.lock()
        defer { lock.unlock() }
        return _customPresets
    }

    public var activeSelection: ActivePresetSelection {
        lock.lock()
        defer { lock.unlock() }
        return _activeSelection
    }

    public var savedManualRPM: [Int: Float] {
        lock.lock()
        defer { lock.unlock() }
        return _savedManualRPM
    }

    public var menuBarSettings: MenuBarDisplaySettings {
        lock.lock()
        defer { lock.unlock() }
        return _menuBarSettings
    }

    public var powerAutomation: PowerSourceAutomationSettings {
        lock.lock()
        defer { lock.unlock() }
        return _powerAutomation
    }

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        loadPresets()
    }

    public func loadPresets() {
        lock.lock()
        defer { lock.unlock() }

        if let data = userDefaults.data(forKey: userDefaultsKey),
           let decoded = try? JSONDecoder().decode([CustomCurvePreset].self, from: data) {
            self._customPresets = decoded
        } else {
            self._customPresets = [
                CustomCurvePreset(
                    name: "Gaming Performance",
                    sensorBinding: .gpuPeak,
                    controlPoints: [
                        CurveControlPoint(temperature: 45.0, rpmPercentage: 25.0),
                        CurveControlPoint(temperature: 65.0, rpmPercentage: 60.0),
                        CurveControlPoint(temperature: 78.0, rpmPercentage: 85.0),
                        CurveControlPoint(temperature: 88.0, rpmPercentage: 100.0)
                    ]
                ),
                CustomCurvePreset(
                    name: "Studio Recording",
                    sensorBinding: .cpuAverage,
                    controlPoints: [
                        CurveControlPoint(temperature: 40.0, rpmPercentage: 0.0),
                        CurveControlPoint(temperature: 65.0, rpmPercentage: 20.0),
                        CurveControlPoint(temperature: 80.0, rpmPercentage: 50.0),
                        CurveControlPoint(temperature: 92.0, rpmPercentage: 100.0)
                    ]
                )
            ]
            saveCustomPresetsInternal()
        }

        if let manualData = userDefaults.data(forKey: manualRPMKey),
           let decodedManual = try? JSONDecoder().decode([Int: Float].self, from: manualData) {
            self._savedManualRPM = decodedManual.filter { $0.value.isFinite }
        } else {
            self._savedManualRPM = [:]
        }

        if let mbData = userDefaults.data(forKey: menuBarDisplayKey),
           let decodedMB = try? JSONDecoder().decode(MenuBarDisplaySettings.self, from: mbData) {
            self._menuBarSettings = decodedMB.sanitized()
        } else {
            self._menuBarSettings = MenuBarDisplaySettings()
        }

        userDefaults.removeObject(forKey: "com.coolmac.batteryChargeSettings.v1")

        if let paData = userDefaults.data(forKey: powerAutomationKey),
           var decodedPA = try? JSONDecoder().decode(PowerSourceAutomationSettings.self, from: paData) {
            if case .custom(let id) = decodedPA.pluggedInSelection, !_customPresets.contains(where: { $0.id == id }) {
                decodedPA.pluggedInSelection = .builtin(.max)
            }
            if case .custom(let id) = decodedPA.batterySelection, !_customPresets.contains(where: { $0.id == id }) {
                decodedPA.batterySelection = .builtin(.auto)
            }
            self._powerAutomation = decodedPA
        } else {
            self._powerAutomation = PowerSourceAutomationSettings()
        }

        if let selectionData = userDefaults.data(forKey: activePresetKey),
           let selection = try? JSONDecoder().decode(ActivePresetSelection.self, from: selectionData) {
            if case .custom(let id) = selection, !_customPresets.contains(where: { $0.id == id }) {
                self._activeSelection = .builtin(.auto)
            } else {
                self._activeSelection = selection
            }
        } else {
            self._activeSelection = .builtin(.auto)
        }
    }

    private func saveCustomPresetsInternal() {
        if let data = try? JSONEncoder().encode(_customPresets) {
            userDefaults.set(data, forKey: userDefaultsKey)
        }
    }

    public func savePreset(_ preset: CustomCurvePreset) {
        lock.lock()
        defer { lock.unlock() }

        var normalized = preset
        normalized.controlPoints.sort { $0.temperature < $1.temperature }
        if let index = _customPresets.firstIndex(where: { $0.id == normalized.id }) {
            _customPresets[index] = normalized
        } else {
            _customPresets.append(normalized)
        }
        saveCustomPresetsInternal()
    }

    public func deletePreset(id: UUID) {
        lock.lock()
        defer { lock.unlock() }

        _customPresets.removeAll { $0.id == id }
        saveCustomPresetsInternal()

        if case .custom(let activeId) = _activeSelection, activeId == id {
            _activeSelection = .builtin(.auto)
            saveActiveSelectionInternal()
        }
        var paChanged = false
        if case .custom(let acId) = _powerAutomation.pluggedInSelection, acId == id {
            _powerAutomation.pluggedInSelection = .builtin(.max)
            paChanged = true
        }
        if case .custom(let batId) = _powerAutomation.batterySelection, batId == id {
            _powerAutomation.batterySelection = .builtin(.auto)
            paChanged = true
        }
        if paChanged, let data = try? JSONEncoder().encode(_powerAutomation) {
            userDefaults.set(data, forKey: powerAutomationKey)
        }
    }

    public func setActiveSelection(_ selection: ActivePresetSelection) {
        lock.lock()
        defer { lock.unlock() }

        guard _activeSelection != selection else { return }
        self._activeSelection = selection
        saveActiveSelectionInternal()
    }

    public func saveManualRPM(_ manualMap: [Int: Float]) {
        lock.lock()
        defer { lock.unlock() }

        let sanitized = manualMap.filter { $0.value.isFinite }
        guard _savedManualRPM != sanitized else { return }
        self._savedManualRPM = sanitized
        if let data = try? JSONEncoder().encode(sanitized) {
            userDefaults.set(data, forKey: manualRPMKey)
        }
    }

    public func saveMenuBarSettings(_ settings: MenuBarDisplaySettings) {
        lock.lock()
        defer { lock.unlock() }

        let sanitized = settings.sanitized()
        guard _menuBarSettings != sanitized else { return }
        self._menuBarSettings = sanitized
        if let data = try? JSONEncoder().encode(sanitized) {
            userDefaults.set(data, forKey: menuBarDisplayKey)
        }
    }

    public func savePowerAutomation(_ settings: PowerSourceAutomationSettings) {
        lock.lock()
        defer { lock.unlock() }

        guard _powerAutomation != settings else { return }
        self._powerAutomation = settings
        if let data = try? JSONEncoder().encode(settings) {
            userDefaults.set(data, forKey: powerAutomationKey)
        }
    }

    private func saveActiveSelectionInternal() {
        if let data = try? JSONEncoder().encode(_activeSelection) {
            userDefaults.set(data, forKey: activePresetKey)
        }
    }

    public func evaluateTargetRPM(
        for fan: FanInfo,
        snapshot: TelemetrySnapshot,
        fixedManualTarget: Float? = nil,
        selection: ActivePresetSelection? = nil
    ) -> (targetRPM: Float, mode: FanMode) {
        let (resolvedSelection, presets, savedManual): (ActivePresetSelection, [CustomCurvePreset], [Int: Float]) = {
            lock.lock()
            defer { lock.unlock() }
            return (selection ?? _activeSelection, _customPresets, _savedManualRPM)
        }()

        switch resolvedSelection {
        case .builtin(let builtin):
            switch builtin {
            case .auto:
                return (fan.minRPM, .auto)

            case .silent:
                let cpuTemp = snapshot.cpuTemperature
                if cpuTemp >= 85.0 {
                    let factor = min(1.0, (cpuTemp - 85.0) / 15.0)
                    let target = fan.minRPM + Float(factor) * (fan.maxRPM - fan.minRPM)
                    return (target, .manual)
                } else {
                    let quietRPM = min(fan.maxRPM, max(fan.minRPM, fan.minRPM + 300.0))
                    return (quietRPM, .manual)
                }

            case .balanced:
                let cpuTemp = snapshot.cpuTemperature
                if cpuTemp <= 45.0 {
                    return (fan.minRPM, .manual)
                } else if cpuTemp >= 80.0 {
                    let target = fan.minRPM + 0.80 * (fan.maxRPM - fan.minRPM)
                    return (target, .manual)
                } else {
                    let progress = (cpuTemp - 45.0) / (80.0 - 45.0)
                    let target = fan.minRPM + Float(progress * 0.80) * (fan.maxRPM - fan.minRPM)
                    return (target, .manual)
                }

            case .turbo:
                let cpuTemp = snapshot.cpuTemperature
                if cpuTemp <= 40.0 {
                    let target = fan.minRPM + 0.30 * (fan.maxRPM - fan.minRPM)
                    return (target, .manual)
                } else if cpuTemp >= 65.0 {
                    let progress = min(1.0, (cpuTemp - 65.0) / 20.0)
                    let target = fan.minRPM + Float(0.85 + progress * 0.15) * (fan.maxRPM - fan.minRPM)
                    return (target, .manual)
                } else {
                    let progress = (cpuTemp - 40.0) / (65.0 - 40.0)
                    let target = fan.minRPM + Float(0.30 + progress * 0.55) * (fan.maxRPM - fan.minRPM)
                    return (target, .manual)
                }

            case .max:
                return (fan.maxRPM, .manual)
            }

        case .custom(let customId):
            guard let custom = presets.first(where: { $0.id == customId }) else {
                return (fan.minRPM, .auto)
            }
            let tempValue: Double
            switch custom.sensorBinding {
            case .cpuAverage:
                tempValue = snapshot.cpuTemperature
            case .gpuPeak:
                tempValue = snapshot.gpuTemperature
            case .ane:
                tempValue = snapshot.aneTemperature
            }
            let percentage = custom.targetPercentage(for: tempValue)
            if percentage <= 0.5 {
                return (0.0, .manual)
            }
            let target = fan.minRPM + Float(percentage / 100.0) * (fan.maxRPM - fan.minRPM)
            return (target, .manual)

        case .manualFixed:
            if let fixed = fixedManualTarget ?? savedManual[fan.id], fixed.isFinite {
                if fixed <= 1.0 {
                    return (0.0, .manual)
                }
                let clamped = max(fan.minRPM, min(fixed, fan.maxRPM))
                return (clamped, .manual)
            }
            let fallback = max(fan.minRPM, min(fan.targetRPM, fan.maxRPM))
            return (fallback, .manual)
        }
    }
}
