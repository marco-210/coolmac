import SwiftUI

public enum FanSpinPhysics {
    /// Normalized speed above `minRPM` in `0.0...1.0`.
    public static func normalizedSpeed(rpm: Float, minRPM: Float = 2000.0, maxRPM: Float = 6500.0) -> Double {
        guard rpm.isFinite, rpm >= 50.0 else { return 0.0 }
        let safeMin = minRPM.isFinite ? max(0.0, minRPM) : 2000.0
        let safeMax = maxRPM.isFinite ? max(safeMin + 100.0, maxRPM) : max(safeMin + 100.0, 6500.0)
        let span = max(100.0, safeMax - safeMin)
        return Double(max(0.0, min(1.0, (rpm - safeMin) / span)))
    }

    /// Maps real fan RPM to visual angular velocity (degrees/sec).
    /// - `< 50 RPM`: `0°/s` (stopped)
    /// - At `minRPM` (low idle speed, ~0%): `55°/s` (slow, calm rotation)
    /// - At 50% speed: `~337°/s` (medium rotation)
    /// - At `maxRPM` (100% full blast): `680°/s` (fast rotation, >12× idle speed)
    public static func degreesPerSecond(rpm: Float, minRPM: Float = 2000.0, maxRPM: Float = 6500.0) -> Double {
        guard rpm.isFinite, rpm >= 50.0 else { return 0.0 }
        let norm = normalizedSpeed(rpm: rpm, minRPM: minRPM, maxRPM: maxRPM)
        let curved = pow(norm, 1.15)
        return 55.0 + curved * 625.0
    }
}

private final class SpinPhaseAccumulator: @unchecked Sendable {
    var angleDegrees: Double = 0.0
    var lastTimestamp: TimeInterval?

    func advance(to now: TimeInterval, degreesPerSecond: Double) -> Angle {
        guard degreesPerSecond > 0.0 else {
            lastTimestamp = now
            return .degrees(angleDegrees)
        }
        if let last = lastTimestamp {
            let dt = min(0.25, max(0.0, now - last))
            angleDegrees = (angleDegrees + dt * degreesPerSecond).truncatingRemainder(dividingBy: 360.0)
        }
        lastTimestamp = now
        return .degrees(angleDegrees)
    }
}

public struct SpinningFanGlyphView: View {
    @Environment(\.controlActiveState) private var controlActiveState

    public var rpm: Float
    public var minRPM: Float
    public var maxRPM: Float
    public var pointSize: CGFloat
    public var color: Color

    @State private var phase = SpinPhaseAccumulator()

    public init(
        rpm: Float,
        minRPM: Float = 2000.0,
        maxRPM: Float = 6500.0,
        pointSize: CGFloat = 15.0,
        color: Color = .primary
    ) {
        self.rpm = rpm
        self.minRPM = minRPM
        self.maxRPM = maxRPM
        self.pointSize = pointSize
        self.color = color
    }

    public var body: some View {
        let degPerSec = FanSpinPhysics.degreesPerSecond(rpm: rpm, minRPM: minRPM, maxRPM: maxRPM)
        let isPaused = degPerSec <= 0.0
            || controlActiveState == .inactive
            || !FanViewModel.shared.isAnyUIVisible
            || FanViewModel.shared.isScreenSleeping
        let frameInterval = degPerSec < 160.0 ? (1.0 / 15.0) : (1.0 / 24.0)

        TimelineView(.animation(minimumInterval: frameInterval, paused: isPaused)) { context in
            let currentAngle = phase.advance(
                to: context.date.timeIntervalSinceReferenceDate,
                degreesPerSecond: isPaused ? 0.0 : degPerSec
            )
            Image(systemName: "fanblades.fill")
                .font(.system(size: pointSize, weight: .semibold))
                .foregroundStyle(color)
                .rotationEffect(currentAngle)
        }
    }
}

public struct FanSpinnerView: View {
    @Environment(\.controlActiveState) private var controlActiveState

    public var rpm: Float
    public var minRPM: Float
    public var maxRPM: Float
    public var size: CGFloat
    public var tintColor: Color

    @State private var phase = SpinPhaseAccumulator()

    public init(
        rpm: Float,
        minRPM: Float = 2000.0,
        maxRPM: Float = 6500.0,
        size: CGFloat = 80.0,
        tintColor: Color = .blue
    ) {
        self.rpm = rpm
        self.minRPM = minRPM.isFinite ? max(0.0, minRPM) : 2000.0
        self.maxRPM = max(self.minRPM + 100.0, maxRPM.isFinite ? maxRPM : 6500.0)
        self.size = size
        self.tintColor = tintColor
    }

    public var body: some View {
        let normalizedSpeed = FanSpinPhysics.normalizedSpeed(rpm: rpm, minRPM: minRPM, maxRPM: maxRPM)
        let degPerSec = FanSpinPhysics.degreesPerSecond(rpm: rpm, minRPM: minRPM, maxRPM: maxRPM)
        let isPaused = degPerSec <= 0.0
            || controlActiveState == .inactive
            || !FanViewModel.shared.isDashboardVisible
            || FanViewModel.shared.isScreenSleeping
        let frameInterval = degPerSec < 160.0 ? (1.0 / 15.0) : (1.0 / 24.0)

        TimelineView(.animation(minimumInterval: frameInterval, paused: isPaused)) { context in
            let currentAngle = phase.advance(
                to: context.date.timeIntervalSinceReferenceDate,
                degreesPerSecond: isPaused ? 0.0 : degPerSec
            )

            ZStack {
                Circle()
                    .fill(tintColor.opacity(0.10 + normalizedSpeed * 0.08))
                    .frame(width: size, height: size)

                Circle()
                    .strokeBorder(tintColor.opacity(0.28 + normalizedSpeed * 0.25), lineWidth: max(1.6, size * 0.032))
                    .frame(width: size, height: size)

                Image(systemName: "fanblades.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(tintColor)
                    .frame(width: size * 0.60, height: size * 0.60)
                    .rotationEffect(currentAngle)
            }
        }
        .frame(width: size, height: size)
    }
}
