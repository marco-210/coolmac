import SwiftUI
import AppKit

public struct PanelCapsuleSlider: View {
    @Environment(\.colorScheme) private var colorScheme

    @Binding public var value: Double
    public var range: ClosedRange<Double>
    public var detentValue: Double?
    public var leadingSymbol: String?
    public var tint: Color
    public var animateExternalChanges: Bool
    public var showsZeroAsOff: Bool?
    public var onEditingChanged: ((Bool) -> Void)?

    @State private var isDragging = false
    @State private var isHovered = false
    @State private var rawDragValue: Double? = nil
    @State private var hasAppeared = false

    public init(
        value: Binding<Double>,
        in range: ClosedRange<Double>,
        detentValue: Double? = nil,
        leadingSymbol: String? = nil,
        tint: Color = .teal,
        animateExternalChanges: Bool = true,
        showsZeroAsOff: Bool? = nil,
        onEditingChanged: ((Bool) -> Void)? = nil
    ) {
        self._value = value
        self.range = range
        self.detentValue = detentValue
        self.leadingSymbol = leadingSymbol
        self.tint = tint
        self.animateExternalChanges = animateExternalChanges
        self.showsZeroAsOff = showsZeroAsOff
        self.onEditingChanged = onEditingChanged
    }

    private static let detentTrackFraction: Double = 0.20

    private var displayedValue: Double {
        if isDragging, let raw = rawDragValue, let detent = detentValue, range.lowerBound <= 1.0 {
            return FanSpeedDamping.dampedVisualValue(
                rawDragValue: raw,
                resolvedValue: value,
                detentValue: detent,
                maxValue: range.upperBound
            )
        }
        return value
    }

    private func valueToNormalized(_ rawVal: Double) -> Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0, rawVal.isFinite else { return 0 }
        let clamped = max(range.lowerBound, min(rawVal, range.upperBound))

        if let detent = detentValue, detent > range.lowerBound, detent < range.upperBound {
            if clamped <= detent {
                let lowSpan = max(1e-6, detent - range.lowerBound)
                return ((clamped - range.lowerBound) / lowSpan) * Self.detentTrackFraction
            } else {
                let highSpan = max(1e-6, range.upperBound - detent)
                return Self.detentTrackFraction + ((clamped - detent) / highSpan) * (1.0 - Self.detentTrackFraction)
            }
        }
        return (clamped - range.lowerBound) / span
    }

    private func normalizedToValue(_ norm: Double) -> Double {
        let clampedNorm = max(0.0, min(1.0, norm))
        if let detent = detentValue, detent > range.lowerBound, detent < range.upperBound {
            if clampedNorm <= Self.detentTrackFraction {
                let t = clampedNorm / max(1e-6, Self.detentTrackFraction)
                return range.lowerBound + t * (detent - range.lowerBound)
            } else {
                let t = (clampedNorm - Self.detentTrackFraction) / max(1e-6, 1.0 - Self.detentTrackFraction)
                return detent + t * (range.upperBound - detent)
            }
        }
        return range.lowerBound + clampedNorm * (range.upperBound - range.lowerBound)
    }

    private var normalized: Double {
        valueToNormalized(displayedValue)
    }

    private var detentNormalized: Double? {
        guard let detent = detentValue else { return nil }
        let span = range.upperBound - range.lowerBound
        guard span > 0, detent > range.lowerBound, detent < range.upperBound else { return nil }
        return Self.detentTrackFraction
    }

    private var isZeroOff: Bool {
        let useZeroOff = showsZeroAsOff ?? (detentValue != nil || (range.lowerBound <= 0.0 && range.upperBound > 100.0))
        return useZeroOff && range.lowerBound <= 1.0 && value <= 1.0
    }

    public var body: some View {
        let trackHeight: CGFloat = 22
        let thumbSize: CGFloat = 18
        let inset: CGFloat = (trackHeight - thumbSize) / 2.0

        GeometryReader { geo in
            let totalWidth = max(trackHeight, geo.size.width)
            let usableTravel = max(0, totalWidth - thumbSize - inset * 2)
            let thumbCenterX = inset + thumbSize / 2 + CGFloat(normalized) * usableTravel
            let fillWidth = isZeroOff
                ? trackHeight
                : max(trackHeight, thumbCenterX + thumbSize / 2 + inset)

            ZStack(alignment: .leading) {
                // Recessed capsule groove
                Capsule(style: .continuous)
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.07))
                    .frame(height: trackHeight)
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.10), lineWidth: 1)
                    )

                // Active fill bar
                Capsule(style: .continuous)
                    .fill(
                        isZeroOff
                            ? Color.secondary.opacity(colorScheme == .dark ? 0.28 : 0.22)
                            : tint.opacity(colorScheme == .dark ? 0.82 : 0.88)
                    )
                    .frame(width: min(totalWidth, fillWidth), height: trackHeight)

                // 2,000 RPM Damping Detent Notch (at 1/5 track width)
                if let dNorm = detentNormalized {
                    let detentX = inset + thumbSize / 2 + CGFloat(dNorm) * usableTravel
                    RoundedRectangle(cornerRadius: 1, style: .continuous)
                        .fill(
                            thumbCenterX >= detentX
                                ? Color.white.opacity(0.65)
                                : Color.primary.opacity(colorScheme == .dark ? 0.38 : 0.28)
                        )
                        .frame(width: 2, height: 10)
                        .position(x: detentX, y: trackHeight / 2)
                        .allowsHitTesting(false)
                }

                if let leadingSymbol {
                    Image(systemName: isZeroOff ? "slash.circle.fill" : leadingSymbol)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(
                            thumbCenterX > 26
                                ? Color.white.opacity(0.92)
                                : Color.secondary
                        )
                        .padding(.leading, 8)
                        .allowsHitTesting(false)
                }

                // Crisp circular thumb with subtle offset shadow
                Circle()
                    .fill(Color.white)
                    .frame(width: thumbSize, height: thumbSize)
                    .scaleEffect(isDragging ? 1.05 : (isHovered ? 1.02 : 1.0))
                    .shadow(color: Color.black.opacity(0.22), radius: 3, x: 0, y: 1.5)
                    .overlay(
                        Circle()
                            .strokeBorder(Color.black.opacity(0.08), lineWidth: 0.5)
                    )
                    .position(x: thumbCenterX, y: trackHeight / 2)
            }
            .frame(width: totalWidth, height: trackHeight)
            .contentShape(Rectangle())
            .animation(
                (isDragging || !animateExternalChanges || !hasAppeared) ? nil : .snappy(duration: 0.25),
                value: normalized
            )
            .transaction { transaction in
                if !hasAppeared {
                    transaction.animation = nil
                }
            }
            .onAppear {
                hasAppeared = true
            }
            .onHover { hovering in
                isHovered = hovering
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        if !isDragging {
                            isDragging = true
                            onEditingChanged?(true)
                        }
                        let clampedX = max(inset + thumbSize / 2, min(drag.location.x, totalWidth - inset - thumbSize / 2))
                        let ratio = usableTravel > 0 ? Double((clampedX - inset - thumbSize / 2) / usableTravel) : 0
                        let nextRaw = normalizedToValue(ratio)
                        let clampedRaw = max(range.lowerBound, min(nextRaw, range.upperBound))
                        rawDragValue = clampedRaw

                        if let detent = detentValue, range.lowerBound <= 1.0 {
                            let resolved = Double(
                                FanSpeedDamping.resolveTargetRPM(
                                    rawRPM: Float(clampedRaw),
                                    minRPM: Float(detent),
                                    maxRPM: Float(range.upperBound),
                                    previousRPM: Float(value)
                                )
                            )
                            let crossedZeroDetent = (value <= 1.0 && resolved >= detent) || (value >= detent && resolved <= 1.0)
                            if crossedZeroDetent {
                                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)
                            }
                            value = resolved
                        } else {
                            value = clampedRaw
                        }
                    }
                    .onEnded { _ in
                        withAnimation(.snappy(duration: 0.2)) {
                            rawDragValue = nil
                            isDragging = false
                        }
                        onEditingChanged?(false)
                    }
            )
        }
        .frame(height: 22)
    }
}
