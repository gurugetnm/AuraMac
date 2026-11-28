// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

// Resolve the property-wrapper type explicitly; CLT does not ship the SDK 27 State macro plugin.
typealias ViewState<Value> = SwiftUI.State<Value>

struct StudioCard<Content: View>: View {
    var title: String
    var subtitle: String? = nil
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !title.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                    if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary) }
                }
            }
            content()
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.primary.opacity(0.07)))
    }
}

struct PageHeading: View {
    let title: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 29, weight: .bold, design: .rounded))
            Text(subtitle).font(.callout).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct StatusPill: View {
    let text: String
    var active = true
    var body: some View {
        HStack(spacing: 6) { Circle().fill(active ? Color.green : Color.orange).frame(width: 6, height: 6); Text(text).font(.caption.weight(.medium)) }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(.primary.opacity(0.045), in: Capsule())
    }
}

struct SwatchRow: View {
    var colors: [String]
    var selected: String
    var choose: (String) -> Void
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 28, maximum: 38))], alignment: .leading, spacing: 10) {
            ForEach(Array(colors.enumerated()), id: \.offset) { _, hex in
                Button { choose(hex) } label: {
                    Circle().fill(Color(hex: hex)).frame(width: 27, height: 27)
                        .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1))
                        .padding(4).overlay(Circle().strokeBorder(selected.uppercased() == hex.uppercased() ? Color.primary.opacity(0.7) : .clear, lineWidth: 1.5))
                }.buttonStyle(.plain).help("#\(hex)").accessibilityLabel("Select colour \(hex)")
            }
        }
    }
}

/// Original P303 illustration: symmetric shell, split buttons, scroll wheel and single logo zone.
struct MousePreview: View {
    var color: Color
    var brightness: Double = 1
    var off = false
    var body: some View {
        GeometryReader { proxy in
            let width = min(proxy.size.width * 0.65, proxy.size.height * 0.53)
            let height = width * 1.62
            ZStack {
                Ellipse().fill(color.opacity(off ? 0 : 0.13)).frame(width: width * 1.65, height: height * 0.62).blur(radius: 40).offset(y: height * 0.22)
                VStack(spacing: -2) {
                    RoundedRectangle(cornerRadius: 3).fill(Color(white: 0.15)).frame(width: 5, height: 36)
                    ZStack {
                        MouseShell().fill(LinearGradient(colors: [Color(white: 0.24), Color(white: 0.09), Color(white: 0.14)], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .shadow(color: .black.opacity(0.3), radius: 18, y: 16)
                        MouseShell().stroke(LinearGradient(colors: [.white.opacity(0.3), .white.opacity(0.03), .white.opacity(0.16)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.2)
                        Path { path in
                            path.move(to: CGPoint(x: width * 0.5, y: 0)); path.addLine(to: CGPoint(x: width * 0.5, y: height * 0.40))
                            path.move(to: CGPoint(x: width * 0.08, y: height * 0.37)); path.addQuadCurve(to: CGPoint(x: width * 0.92, y: height * 0.37), control: CGPoint(x: width * 0.5, y: height * 0.48))
                        }.stroke(.black.opacity(0.8), lineWidth: 2)
                        RoundedRectangle(cornerRadius: 8).fill(.black).frame(width: width * 0.14, height: height * 0.17).offset(y: -height * 0.29)
                        VStack(spacing: 4) {
                            ForEach(0..<7, id: \.self) { _ in Capsule().fill(.white.opacity(0.14)).frame(width: width * 0.085, height: 2) }
                        }.offset(y: -height * 0.29)
                        LogoMark().fill(off ? Color(white: 0.2) : color.opacity(max(0.1, brightness)))
                            .frame(width: width * 0.35, height: height * 0.115)
                            .shadow(color: off ? .clear : color.opacity(brightness * 0.9), radius: 11)
                            .offset(y: height * 0.20)
                    }.frame(width: width, height: height)
                }
            }.frame(width: proxy.size.width, height: proxy.size.height)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("P303 illustration. Single logo zone. \(off ? "Off" : "Selected colour") preview, not hardware feedback.")
    }
}

private struct MouseShell: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0.5, y: 0.015))
        p.addCurve(to: CGPoint(x: 0.12, y: 0.10), control1: CGPoint(x: 0.29, y: 0.015), control2: CGPoint(x: 0.16, y: 0.035))
        p.addCurve(to: CGPoint(x: 0.07, y: 0.54), control1: CGPoint(x: 0.04, y: 0.23), control2: CGPoint(x: 0.13, y: 0.38))
        p.addCurve(to: CGPoint(x: 0.08, y: 0.86), control1: CGPoint(x: 0.02, y: 0.67), control2: CGPoint(x: 0.015, y: 0.79))
        p.addCurve(to: CGPoint(x: 0.5, y: 0.99), control1: CGPoint(x: 0.15, y: 0.96), control2: CGPoint(x: 0.32, y: 0.99))
        p.addCurve(to: CGPoint(x: 0.92, y: 0.86), control1: CGPoint(x: 0.68, y: 0.99), control2: CGPoint(x: 0.85, y: 0.96))
        p.addCurve(to: CGPoint(x: 0.93, y: 0.54), control1: CGPoint(x: 0.985, y: 0.79), control2: CGPoint(x: 0.98, y: 0.67))
        p.addCurve(to: CGPoint(x: 0.88, y: 0.10), control1: CGPoint(x: 0.87, y: 0.38), control2: CGPoint(x: 0.96, y: 0.23))
        p.addCurve(to: CGPoint(x: 0.5, y: 0.015), control1: CGPoint(x: 0.84, y: 0.035), control2: CGPoint(x: 0.71, y: 0.015))
        p.closeSubpath()
        return p.applying(CGAffineTransform(scaleX: rect.width, y: rect.height))
    }
}

private struct LogoMark: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0.02, y: 0.66)); p.addLine(to: CGPoint(x: 0.32, y: 0.28)); p.addLine(to: CGPoint(x: 1, y: 0.03))
        p.addLine(to: CGPoint(x: 0.78, y: 0.31)); p.addLine(to: CGPoint(x: 0.38, y: 0.51)); p.closeSubpath()
        p.move(to: CGPoint(x: 0.16, y: 0.76)); p.addLine(to: CGPoint(x: 0.49, y: 0.60)); p.addLine(to: CGPoint(x: 0.86, y: 0.40))
        p.addLine(to: CGPoint(x: 0.59, y: 0.87)); p.addLine(to: CGPoint(x: 0.29, y: 0.99)); p.closeSubpath()
        return p.applying(CGAffineTransform(scaleX: rect.width, y: rect.height))
    }
}
