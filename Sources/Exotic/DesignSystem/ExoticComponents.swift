import ExoticCore
import SwiftUI
import AppKit

/// Pure-code Exotic logo: three crisp horizontal purple lines on a solid black background.
public struct ExoticMarkView: View {
    public var size: CGFloat = 24

    public init(size: CGFloat = 24) {
        self.size = size
    }

    public var body: some View {
        Canvas { context, canvasSize in
            let w = canvasSize.width
            let h = canvasSize.height
            let corner = min(w, h) * 0.22

            // Solid black rounded square background
            let bgRect = CGRect(x: 0, y: 0, width: w, height: h)
            let bgPath = Path(roundedRect: bgRect, cornerRadius: corner, style: .continuous)
            context.fill(bgPath, with: .color(.black))

            // Three crisp horizontal purple lines
            let barWidth = w * 0.56
            let barHeight = max(1.5, h * 0.11)
            let barX = (w - barWidth) / 2
            let barRadius = barHeight / 2
            let yPositions: [CGFloat] = [h * 0.28, h * 0.50, h * 0.72]

            for centerY in yPositions {
                let rect = CGRect(
                    x: barX,
                    y: centerY - barHeight / 2,
                    width: barWidth,
                    height: barHeight
                )
                let path = Path(roundedRect: rect, cornerRadius: barRadius)
                context.fill(path, with: .color(ExoticTheme.accent))
            }
        }
        .frame(width: size, height: size)
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                .strokeBorder(ExoticTheme.hairlineStrong, lineWidth: 0.5)
        )
        .accessibilityHidden(true)
    }

    /// Renders the exact same 3-horizontal-purple-lines-on-black logo into an NSImage for the macOS Dock icon.
    @MainActor
    public static func makeAppIconImage(size: CGFloat = 512) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size))
        image.lockFocus()
        defer { image.unlockFocus() }

        let rect = NSRect(x: 0, y: 0, width: size, height: size)
        let corner = size * 0.22

        NSColor.black.setFill()
        NSBezierPath(roundedRect: rect, xRadius: corner, yRadius: corner).fill()

        let purple = NSColor(red: 0.486, green: 0.227, blue: 0.929, alpha: 1.0)
        purple.setFill()

        let barWidth = size * 0.56
        let barHeight = size * 0.11
        let barX = (size - barWidth) / 2
        let barRadius = barHeight / 2
        let yCenters: [CGFloat] = [size * 0.28, size * 0.50, size * 0.72]

        for centerY in yCenters {
            let barRect = NSRect(
                x: barX,
                y: centerY - barHeight / 2,
                width: barWidth,
                height: barHeight
            )
            NSBezierPath(roundedRect: barRect, xRadius: barRadius, yRadius: barRadius).fill()
        }

        return image
    }
}

/// Quiet, hairline-bordered pro surface panel (12pt outer radius, 16pt padding).
public struct ProPanel<Content: View>: View {
    private let title: String?
    private let subtitle: String?
    private let content: Content

    public init(
        _ title: String? = nil,
        subtitle: String? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if title != nil || subtitle != nil {
                VStack(alignment: .leading, spacing: 2) {
                    if let title {
                        Text(title)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(ExoticTheme.textPrimary)
                    }
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(ExoticTheme.textMuted)
                    }
                }
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(ExoticTheme.surfacePrimary)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(ExoticTheme.hairline, lineWidth: 1)
        )
    }
}

/// Quiet status indicator dot + sentence-case label.
public struct StatusIndicator: View {
    public let label: String
    public let color: Color

    public init(label: String, color: Color) {
        self.label = label
        self.color = color
    }

    public var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(ExoticTheme.textSecondary)
                .lineLimit(1)
        }
    }
}

/// Unslopped stat card: label, tabular figure, and comparison detail only.
public struct MetricTile: View {
    public let label: String
    public let value: String
    public let detail: String
    public let systemImage: String

    public init(label: String, value: String, detail: String, systemImage: String) {
        self.label = label
        self.value = value
        self.detail = detail
        self.systemImage = systemImage
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(ExoticTheme.textSecondary)
            Text(value)
                .font(.system(size: 24, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(ExoticTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(detail)
                .font(.system(size: 11))
                .foregroundStyle(ExoticTheme.textMuted)
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(ExoticTheme.surfaceElevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(ExoticTheme.hairline, lineWidth: 1)
        )
    }
}
