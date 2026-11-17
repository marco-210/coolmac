import SwiftUI

public struct ThermalGaugeView: View {
    @Environment(\.colorScheme) private var colorScheme

    public var temperature: Double
    public var minTemp: Double
    public var maxTemp: Double
    public var title: String
    public var icon: String
    public var size: CGFloat

    public init(
        temperature: Double,
        minTemp: Double = 25.0,
        maxTemp: Double = 105.0,
        title: String = "CPU Temp",
        icon: String = "cpu",
        size: CGFloat = 112.0
    ) {
        self.temperature = temperature
        self.minTemp = minTemp
        self.maxTemp = maxTemp
        self.title = title
        self.icon = icon
        self.size = size
    }

    private var safeTemperature: Double {
        temperature.isFinite ? temperature : minTemp
    }

    private var progress: Double {
        guard maxTemp > minTemp, temperature.isFinite else { return 0.0 }
        let clamped = max(minTemp, min(temperature, maxTemp))
        return (clamped - minTemp) / (maxTemp - minTemp)
    }

    private var thermalColor: Color {
        if safeTemperature < 52.0 {
            return Color(red: 0.14, green: 0.58, blue: 0.94)
        } else if safeTemperature < 68.0 {
            return Color(red: 0.14, green: 0.72, blue: 0.40)
        } else if safeTemperature < 82.0 {
            return Color(red: 0.94, green: 0.56, blue: 0.06)
        } else {
            return Color(red: 0.92, green: 0.24, blue: 0.24)
        }
    }

    private var gradientColors: [Color] {
        if safeTemperature < 52.0 {
            return [Color(red: 0.14, green: 0.58, blue: 0.94), Color(red: 0.12, green: 0.74, blue: 0.60)]
        } else if safeTemperature < 68.0 {
            return [Color(red: 0.14, green: 0.74, blue: 0.52), Color(red: 0.94, green: 0.66, blue: 0.10)]
        } else if safeTemperature < 82.0 {
            return [Color(red: 0.94, green: 0.56, blue: 0.06), Color(red: 0.94, green: 0.34, blue: 0.14)]
        } else {
            return [Color(red: 0.94, green: 0.34, blue: 0.14), Color(red: 0.90, green: 0.18, blue: 0.20)]
        }
    }

    public var body: some View {
        VStack(spacing: 5) {
            ZStack {
                Circle()
                    .trim(from: 0.15, to: 0.85)
                    .stroke(
                        Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.09),
                        style: StrokeStyle(lineWidth: size * 0.085, lineCap: .round)
                    )
                    .rotationEffect(.degrees(90))
                    .frame(width: size, height: size)

                Circle()
                    .trim(from: 0.15, to: 0.15 + (0.70 * progress))
                    .stroke(
                        AngularGradient(
                            gradient: Gradient(colors: gradientColors),
                            center: .center,
                            startAngle: .degrees(144),
                            endAngle: .degrees(396)
                        ),
                        style: StrokeStyle(lineWidth: size * 0.085, lineCap: .round)
                    )
                    .rotationEffect(.degrees(90))
                    .frame(width: size, height: size)
                    .animation(.snappy(duration: 0.35), value: progress)

                VStack(spacing: 2) {
                    Image(systemName: icon)
                        .font(.system(size: size * 0.14, weight: .semibold))
                        .foregroundStyle(thermalColor)

                    HStack(alignment: .firstTextBaseline, spacing: 1) {
                        Text("\(Int(round(safeTemperature)))")
                            .font(.system(size: size * 0.25, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .contentTransition(.numericText(value: safeTemperature))
                            .animation(.snappy, value: safeTemperature)

                        Text("°C")
                            .font(.system(size: size * 0.12, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(width: size, height: size)

            Text(title)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}
