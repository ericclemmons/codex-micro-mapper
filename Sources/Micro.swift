import AppKit
import SwiftUI

// What the parts of the Micro look like from above. Only looks: Views.swift says what they do.

/// The frosted case, and the metal plate with its screws and print.
struct MicroCase: View {
    static let size: CGFloat = 408
    static let key: CGFloat = 72
    private let plate: CGFloat = 340

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 50, style: .continuous)
                .fill(LinearGradient(
                    colors: [Color(red: 0.93, green: 0.91, blue: 0.89), Color(red: 0.80, green: 0.77, blue: 0.75)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
                .overlay(
                    RoundedRectangle(cornerRadius: 50, style: .continuous)
                        .strokeBorder(LinearGradient(colors: [.white, .white.opacity(0.25)], startPoint: .top, endPoint: .bottom), lineWidth: 2)
                )
                .shadow(color: .black.opacity(0.3), radius: 11, y: 6)
            // The case bends down to the plate.
            ForEach(0..<6) { step in
                RoundedRectangle(cornerRadius: 18 + CGFloat(step), style: .continuous)
                    .fill(.black.opacity(0.03))
                    .frame(width: plate + CGFloat(step) * 2.5, height: plate + CGFloat(step) * 2.5)
            }
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(LinearGradient(
                    stops: [.init(color: Color(white: 0.97), location: 0), .init(color: Color(white: 0.85), location: 0.4),
                            .init(color: Color(white: 0.94), location: 0.65), .init(color: Color(white: 0.80), location: 1)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.9), lineWidth: 1))
                .frame(width: plate, height: plate)
            Group {
                screw.offset(x: -157, y: -157)
                screw.offset(x: 157, y: -157)
                screw.offset(x: -157, y: 157)
                screw.offset(x: 157, y: 157)
            }
            Group {
                Image(systemName: "arrow.up").font(.system(size: 10, weight: .medium)).offset(y: -161)
                print("Let's build").offset(y: 161)
                print("Work Louder | OpenAI 2026").rotationEffect(.degrees(-90)).offset(x: -161)
                print("You can just build things").rotationEffect(.degrees(90)).offset(x: 161)
            }
            .foregroundStyle(.black.opacity(0.8))
        }
    }

    private func print(_ words: String) -> some View {
        Text(words).font(.system(size: 8)).fixedSize()
    }

    private var screw: some View {
        ZStack {
            Circle().fill(Color(white: 0.13)).shadow(color: .black.opacity(0.4), radius: 1, y: 1)
            Circle().strokeBorder(.white.opacity(0.18), lineWidth: 1)
            Image(systemName: "hexagon.fill").font(.system(size: 7)).foregroundStyle(.black)
        }
        .frame(width: 15, height: 15)
    }
}

/// A round white cap. One half stands up, so you can grip it.
struct MicroKnob: View {
    var body: some View {
        ZStack {
            Circle().fill(Color(white: 0.80)).offset(x: 2, y: 4)
                .shadow(color: .black.opacity(0.35), radius: 4, x: 1, y: 3)
            Circle().fill(LinearGradient(colors: [Color(white: 0.84), Color(white: 0.93)], startPoint: .topTrailing, endPoint: .bottomLeading))
            Circle().trim(from: 0, to: 0.5)
                .fill(LinearGradient(colors: [.white, Color(white: 0.96)], startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(0.35), radius: 2.5, y: 2)
                .rotationEffect(.degrees(236))
        }
        .frame(width: 72, height: 72)
    }
}

/// A black cap on a bare circuit board.
struct MicroStick: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 9)
                .fill(Color(red: 0.90, green: 0.85, blue: 0.69))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(.black.opacity(0.85), style: StrokeStyle(lineWidth: 3, dash: [6, 3])))
                .frame(width: 60, height: 60)
            Circle()
                .fill(RadialGradient(colors: [Color(white: 0.24), Color(white: 0.06)], center: .init(x: 0.4, y: 0.35), startRadius: 1, endRadius: 30))
                .overlay(Circle().strokeBorder(.white.opacity(0.12), lineWidth: 1))
                .frame(width: 54, height: 54)
                .shadow(color: .black.opacity(0.5), radius: 4, y: 4)
        }
        .frame(width: 72, height: 72)
    }
}

/// Three little lights, and the round black window next to them.
struct MicroSensor: View {
    var body: some View {
        HStack(spacing: 7) {
            VStack(spacing: 9) {
                ForEach(0..<3) { _ in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color(red: 0.95, green: 0.90, blue: 0.62))
                        .overlay(RoundedRectangle(cornerRadius: 1).strokeBorder(Color(white: 0.55), lineWidth: 0.5))
                        .frame(width: 8, height: 4)
                }
            }
            ZStack {
                Circle().strokeBorder(.white.opacity(0.9), lineWidth: 1.5).frame(width: 45, height: 45)
                Circle().fill(Color(white: 0.07)).frame(width: 30, height: 30)
            }
        }
        .frame(width: 72, height: 72)
    }
}

/// Milky plastic with a light under it.
struct FrostedCap: View {
    var glow: Color
    var lit: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        ZStack {
            shape.fill(Color(white: 0.80)).offset(y: 2).shadow(color: lit ? glow.opacity(0.55) : .black.opacity(0.22), radius: lit ? 6 : 3, y: 2)
            shape.fill(LinearGradient(colors: [Color(white: 0.95), Color(white: 0.87)], startPoint: .top, endPoint: .bottom))
            if lit {
                shape.fill(RadialGradient(colors: [glow.opacity(0.85), glow.opacity(0.42), glow.opacity(0.16)], center: .center, startRadius: 2, endRadius: 46))
            }
            shape.inset(by: 4).strokeBorder(.white.opacity(0.5), lineWidth: 1.5)
            shape.strokeBorder(.white.opacity(0.9), lineWidth: 1)
        }
    }
}

/// A white cap: the top is a little smaller than its foot, and a little hollow.
struct WhiteCap: View {
    var selected: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        ZStack {
            shape.fill(Color(white: 0.76)).offset(y: 2).shadow(color: .black.opacity(0.32), radius: 3.5, y: 3)
            shape.fill(LinearGradient(colors: [.white, Color(white: 0.93)], startPoint: .top, endPoint: .bottom))
            RoundedRectangle(cornerRadius: 26, style: .continuous).inset(by: 5)
                .fill(LinearGradient(colors: [Color(white: 0.93), .white], startPoint: .topLeading, endPoint: .bottomTrailing))
            if selected {
                shape.fill(.purple.opacity(0.16))
                shape.strokeBorder(.purple, lineWidth: 2)
            }
        }
    }
}

/// What is printed on a cap.
struct CapIcon: View {
    let name: String

    var body: some View {
        if let image = Self.image(name) {
            Image(nsImage: image).resizable().foregroundStyle(.black.opacity(0.85))
        }
    }

    private static func image(_ name: String) -> NSImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "svg") else { return nil }
        let image = NSImage(contentsOf: url)
        image?.isTemplate = true
        return image
    }
}
