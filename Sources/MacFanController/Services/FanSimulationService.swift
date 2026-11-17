import Foundation

public final class FanSimulationService: @unchecked Sendable {
    public static let shared = FanSimulationService()

    private var simFans: [FanInfo] = [
        FanInfo(
            id: 0,
            name: "Left Fan (CPU)",
            currentRPM: 2150.0,
            minRPM: 1250.0,
            maxRPM: 6500.0,
            targetRPM: 2150.0,
            mode: .auto,
            isForced: false
        ),
        FanInfo(
            id: 1,
            name: "Right Fan (GPU)",
            currentRPM: 2200.0,
            minRPM: 1250.0,
            maxRPM: 6500.0,
            targetRPM: 2200.0,
            mode: .auto,
            isForced: false
        )
    ]

    private var simulatedCPUTemp: Double = 48.5
    private var simulatedGPUTemp: Double = 45.2
    private var simulatedANETemp: Double = 41.8
    private var thermalWorkload: Double = 35.0
    private var simulatedLowPowerMode: Bool = false
    private var simulatedBatteryLevel: Double = 84.0
    private var simulatedBatteryTemp: Double = 32.4
    private var simulatedConnectedToPower: Bool = true

    private let lock = NSLock()

    public init() {}

    public func setLowPowerMode(_ enabled: Bool) {
        lock.lock()
        defer { lock.unlock() }
        simulatedLowPowerMode = enabled
    }

    public func setConnectedToPower(_ connected: Bool) {
        lock.lock()
        defer { lock.unlock() }
        simulatedConnectedToPower = connected
    }

    public func isConnectedToPower() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return simulatedConnectedToPower
    }

    public func setSimulatedBatteryPercentage(_ percent: Double) {
        lock.lock()
        defer { lock.unlock() }
        guard percent.isFinite else { return }
        simulatedBatteryLevel = max(5.0, min(100.0, percent))
    }

    public func setSimulatedBatteryTemperature(_ celsius: Double) {
        lock.lock()
        defer { lock.unlock() }
        guard celsius.isFinite else { return }
        simulatedBatteryTemp = max(18.0, min(60.0, celsius))
    }

    public func setTargetRPM(fanIndex: Int, rpm: Float) {
        lock.lock()
        defer { lock.unlock() }

        guard fanIndex >= 0 && fanIndex < simFans.count, rpm.isFinite else { return }
        if rpm <= 1.0 {
            simFans[fanIndex].targetRPM = 0.0
        } else {
            simFans[fanIndex].targetRPM = max(simFans[fanIndex].minRPM, min(rpm, simFans[fanIndex].maxRPM))
        }
        simFans[fanIndex].mode = .manual
        simFans[fanIndex].isForced = true
    }

    public func setFanMode(fanIndex: Int, mode: FanMode) {
        lock.lock()
        defer { lock.unlock() }

        guard fanIndex >= 0 && fanIndex < simFans.count else { return }
        simFans[fanIndex].mode = mode
        simFans[fanIndex].isForced = (mode == .manual)
    }

    public func resetAllToAuto() {
        lock.lock()
        defer { lock.unlock() }

        for i in 0..<simFans.count {
            simFans[i].mode = .auto
            simFans[i].isForced = false
        }
        simulatedConnectedToPower = true
    }

    public func updatePhysics(deltaTime: TimeInterval) {
        lock.lock()
        defer { lock.unlock() }

        let dt = Float(max(0.1, min(deltaTime, 2.0)))

        for i in 0..<simFans.count {
            let target: Float
            if simFans[i].mode == .auto {
                let tempFactor = Float(max(0.0, min(1.0, (simulatedCPUTemp - 40.0) / 45.0)))
                target = simFans[i].minRPM + tempFactor * (simFans[i].maxRPM - simFans[i].minRPM) * 0.75
                simFans[i].targetRPM = target
            } else {
                target = simFans[i].targetRPM
            }

            let diff = target - simFans[i].currentRPM
            let rate: Float = (diff > 0) ? 650.0 : 420.0
            let step = rate * dt

            if abs(diff) <= step {
                simFans[i].currentRPM = target
            } else {
                simFans[i].currentRPM += (diff > 0 ? step : -step)
            }
        }

        guard !simFans.isEmpty else { return }
        let avgRPM = simFans.reduce(Float(0.0)) { $0 + $1.currentRPM } / Float(simFans.count)
        let maxRPM = max(1.0, simFans[0].maxRPM)
        let coolingEffect = Double(avgRPM / maxRPM) * 28.0
        let ambientTarget = 36.0 + thermalWorkload - coolingEffect

        let thermalStep = Double(dt) * 0.35
        simulatedCPUTemp += (ambientTarget - simulatedCPUTemp) * thermalStep
        simulatedGPUTemp += ((ambientTarget - 2.5) - simulatedGPUTemp) * thermalStep
        simulatedANETemp += ((ambientTarget - 5.0) - simulatedANETemp) * thermalStep

        // Battery charge & pack thermal simulation
        let chargeHeatBonus: Double = (simulatedConnectedToPower && simulatedBatteryLevel < 99.5) ? 2.6 : (!simulatedConnectedToPower ? 1.1 : 0.0)
        let targetBatTemp = 28.5 + (thermalWorkload * 0.14) + chargeHeatBonus - (Double(avgRPM / maxRPM) * 3.4)
        simulatedBatteryTemp += (targetBatTemp - simulatedBatteryTemp) * (Double(dt) * 0.25)

        if simulatedConnectedToPower {
            if simulatedBatteryLevel < 100.0 {
                simulatedBatteryLevel = min(100.0, simulatedBatteryLevel + Double(dt) * 0.18)
            }
        } else if simulatedBatteryLevel > 15.0 {
            simulatedBatteryLevel = max(15.0, simulatedBatteryLevel - Double(dt) * 0.28)
        }
    }

    public func setThermalWorkload(_ workload: Double) {
        lock.lock()
        defer { lock.unlock() }
        guard workload.isFinite else { return }
        self.thermalWorkload = max(0.0, min(workload, 75.0))
    }

    public func readFans() -> [FanInfo] {
        lock.lock()
        defer { lock.unlock() }
        return simFans
    }

    public func readSensors() -> [ThermalSensor] {
        lock.lock()
        defer { lock.unlock() }
        return buildSensorsUnlocked()
    }

    private func buildSensorsUnlocked() -> [ThermalSensor] {
        return [
            ThermalSensor(id: "sim_cpu_p0", name: "Simulated CPU P-Core 0", temperature: simulatedCPUTemp + 1.2, category: .cpu),
            ThermalSensor(id: "sim_cpu_p1", name: "Simulated CPU P-Core 1", temperature: simulatedCPUTemp + 0.8, category: .cpu),
            ThermalSensor(id: "sim_cpu_e0", name: "Simulated CPU E-Core Cluster", temperature: simulatedCPUTemp - 2.4, category: .cpu),
            ThermalSensor(id: "sim_gpu_cluster", name: "Simulated GPU Core Matrix", temperature: simulatedGPUTemp, category: .gpu),
            ThermalSensor(id: "sim_ane", name: "Simulated Apple Neural Engine", temperature: simulatedANETemp, category: .ane),
            ThermalSensor(id: "sim_batt", name: "Simulated Battery Gas Gauge", temperature: simulatedBatteryTemp, category: .battery),
            ThermalSensor(id: "sim_nand", name: "Simulated Apple Fabric SSD Controller", temperature: 34.2, category: .storage)
        ]
    }

    public func readSnapshot() -> TelemetrySnapshot {
        lock.lock()
        defer { lock.unlock() }
        return TelemetrySnapshot(fans: simFans, sensors: buildSensorsUnlocked(), timestamp: Date())
    }

    public func readPowerAndBattery() -> (battery: BatteryStateSnapshot, power: PowerTelemetrySnapshot, health: BatteryHealthSnapshot, topApps: [AppEnergyEntry]) {
        lock.lock()
        defer { lock.unlock() }

        let avgRPM = simFans.isEmpty ? 0.0 : simFans.reduce(Float(0.0)) { $0 + $1.currentRPM } / Float(simFans.count)
        let fanPowerWatts = Double(avgRPM / 6500.0) * 3.8
        let lpmFactor = simulatedLowPowerMode ? 0.68 : 1.0
        let socWatts = (8.5 + (thermalWorkload * 0.48)) * lpmFactor
        let displayWatts = simulatedLowPowerMode ? 3.1 : 4.2
        let usbWatts = 2.6
        let systemWatts = socWatts + fanPowerWatts + displayWatts + 3.4
        let pctInt = max(0, min(100, Int(round(simulatedBatteryLevel))))
        let batteryVolts = 11.40 + (Double(pctInt) / 100.0) * 1.45

        let isActivelyCharging: Bool
        let isChargedFlag: Bool
        let chargeTimeState: BatteryChargeTimeState
        let timeToEmptyMins: Int?
        let adapterInputWatts: Double
        let batteryAmps: Double

        if simulatedConnectedToPower {
            if pctInt >= 100 {
                isActivelyCharging = false
                isChargedFlag = true
                chargeTimeState = .charged
                timeToEmptyMins = nil
                batteryAmps = 0.0
                adapterInputWatts = systemWatts + usbWatts
            } else {
                isActivelyCharging = true
                isChargedFlag = false
                let taper = pctInt > 88 ? Double(100 - pctInt) / 12.0 : 1.0
                let chgWatts = max(4.5, 22.0 * taper)
                batteryAmps = chgWatts / batteryVolts
                adapterInputWatts = systemWatts + chgWatts + usbWatts
                let remPct = max(1, 100 - pctInt)
                chargeTimeState = .estimated(minutes: max(4, Int(round(Double(remPct) * 1.6))))
                timeToEmptyMins = nil
            }
        } else {
            isActivelyCharging = false
            isChargedFlag = false
            chargeTimeState = .unavailable
            let dischargeWatts = systemWatts + usbWatts
            batteryAmps = -(dischargeWatts / batteryVolts)
            adapterInputWatts = 0.0
            let fullWh = 5.71 * batteryVolts
            let curWh = fullWh * (Double(pctInt) / 100.0)
            timeToEmptyMins = max(12, Int(round((curWh / max(4.0, dischargeWatts)) * 60.0)))
        }

        let battery = BatteryStateSnapshot(
            isPresent: true,
            percentage: pctInt,
            isCharging: isActivelyCharging,
            isCharged: isChargedFlag,
            isConnectedToPower: simulatedConnectedToPower,
            isLowPowerMode: simulatedLowPowerMode,
            timeToEmptyMinutes: timeToEmptyMins,
            chargeTime: chargeTimeState
        )

        let power = PowerTelemetrySnapshot(
            systemWatts: systemWatts,
            adapterInputWatts: simulatedConnectedToPower ? adapterInputWatts : nil,
            batteryVolts: batteryVolts,
            batteryAmps: batteryAmps,
            displayWatts: displayWatts,
            socPackageWatts: socWatts,
            usbOutputWatts: usbWatts,
            usbPorts: [
                USBPortPower(channel: 1, watts: 2.6, deviceName: "External NVMe SSD")
            ],
            adapterRatedWatts: simulatedConnectedToPower ? 96 : nil,
            chargingPortType: simulatedConnectedToPower ? "MagSafe 3" : nil,
            readAt: Date()
        )

        let health = BatteryHealthSnapshot(
            designCapacityMAh: 6075,
            maximumCapacityMAh: 5710,
            maximumCapacityPercent: 94.0,
            healthPercent: 93.99,
            cycleCount: 86,
            temperatureCelsius: simulatedBatteryTemp,
            condition: .normal,
            uptimeSeconds: ProcessInfo.processInfo.systemUptime
        )

        let apps = [
            AppEnergyEntry(
                id: "/Applications/MacFanController.app",
                name: "CoolMac (Sim)",
                bundlePath: Bundle.main.bundlePath,
                valueText: "0.4 W",
                rawScore: 0.4,
                basis: .cpuEnergy
            ),
            AppEnergyEntry(
                id: "/System/Applications/Utilities/Activity Monitor.app",
                name: "Thermal Render Workload",
                bundlePath: "/System/Applications/Utilities/Activity Monitor.app",
                valueText: String(format: "%.1f W", max(1.2, socWatts * 0.55)),
                rawScore: max(1.2, socWatts * 0.55),
                basis: .cpuEnergy
            )
        ].sorted { $0.rawScore > $1.rawScore }

        return (battery, power, health, apps)
    }
}
