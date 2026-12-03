import SwiftUI

struct ColliePalette {
    var paper: Color
    var ink: Color
    var muted: Color
    var card: Color
    var line: Color
    var green: Color
    var onGreen: Color
    var gold: Color
    var mint: Color
    var sky: Color

    static let light = ColliePalette(
        paper: Color(red: 0xF6 / 255, green: 0xF1 / 255, blue: 0xE6 / 255),
        ink: Color(red: 0x1A / 255, green: 0x18 / 255, blue: 0x14 / 255),
        muted: Color(red: 0x5C / 255, green: 0x57 / 255, blue: 0x4E / 255),
        card: Color(red: 0xFF / 255, green: 0xFC / 255, blue: 0xF6 / 255),
        line: Color(red: 0xDD / 255, green: 0xD4 / 255, blue: 0xC4 / 255),
        green: Color(red: 0x1F / 255, green: 0xA6 / 255, blue: 0x4A / 255),
        onGreen: .white,
        gold: Color(red: 0xFF / 255, green: 0xF6 / 255, blue: 0xD4 / 255),
        mint: Color(red: 0xD7 / 255, green: 0xF3 / 255, blue: 0xEE / 255),
        sky: Color(red: 0xE7 / 255, green: 0xF4 / 255, blue: 0xFB / 255)
    )

    static let dark = ColliePalette(
        paper: Color(red: 0x1A / 255, green: 0x17 / 255, blue: 0x14 / 255),
        ink: Color(red: 0xF6 / 255, green: 0xF1 / 255, blue: 0xE6 / 255),
        muted: Color(red: 0xC8 / 255, green: 0xBB / 255, blue: 0xA8 / 255),
        card: Color(red: 0x2A / 255, green: 0x26 / 255, blue: 0x1F / 255),
        line: Color(red: 0x3E / 255, green: 0x37 / 255, blue: 0x2C / 255),
        green: Color(red: 0x3C / 255, green: 0xB8 / 255, blue: 0x5C / 255),
        onGreen: .white,
        gold: Color(red: 0x4A / 255, green: 0x38 / 255, blue: 0x20 / 255),
        mint: Color(red: 0x1A / 255, green: 0x33 / 255, blue: 0x30 / 255),
        sky: Color(red: 0x1E / 255, green: 0x2C / 255, blue: 0x38 / 255)
    )
}

func colliePalette(_ scheme: ColorScheme) -> ColliePalette {
    scheme == .dark ? .dark : .light
}

struct Wash: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = colliePalette(scheme)
        GeometryReader { geo in
            ZStack {
                palette.paper
                Circle().fill(palette.gold).frame(width: geo.size.width * 1.2).offset(x: -geo.size.width * 0.45, y: -geo.size.height * 0.35)
                Circle().fill(palette.mint).frame(width: geo.size.width * 0.9).offset(x: geo.size.width * 0.45, y: -geo.size.height * 0.2)
                Circle().fill(palette.sky).frame(width: geo.size.width * 0.7).offset(y: geo.size.height * 0.05)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

struct PrimaryButton: View {
    var title: String
    var enabled: Bool = true
    var action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = colliePalette(scheme)
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .foregroundStyle(palette.onGreen)
                .background(palette.green, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.55)
    }
}

struct PageTitle: View {
    var text: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Text(text)
            .font(.system(size: 34, weight: .bold))
            .foregroundStyle(colliePalette(scheme).ink)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CollieCard<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = colliePalette(scheme)
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(palette.line, lineWidth: 1))
    }
}

struct TaskGlyph: View {
    var key: String?
    var title: String

    var body: some View {
        let icon = taskIcon(key ?? suggestTaskIcon(title))
        Text(icon.emoji)
            .font(.system(size: 26))
            .frame(width: 48, height: 48)
            .background(Color(hex: icon.background), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let red = Double((value >> 16) & 0xFF) / 255
        let green = Double((value >> 8) & 0xFF) / 255
        let blue = Double(value & 0xFF) / 255
        self.init(red: red, green: green, blue: blue)
    }
}
