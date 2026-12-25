import CoreText
import SwiftUI
import TaskCore

extension Color {
    private init(light: UInt32, dark: UInt32) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                           blue: CGFloat(hex & 255) / 255, alpha: 1)
        })
    }

    /// The band is a black board with white markings in both appearances.
    static let board = Color(light: 0x000000, dark: 0x000000)
    static let chalk = Color(light: 0xFFFFFF, dark: 0xFFFFFF)
    /// Finished ticks, main buttons and chosen weekdays, with what's drawn on them.
    static let fill = Color(light: 0x000000, dark: 0xFFFFFF)
    static let onFill = Color(light: 0xFFFFFF, dark: 0x000000)
    /// Native switches and calendars. Mid-grey in dark, so a switch's white knob stays visible.
    static let control = Color(light: 0x000000, dark: 0x8C8C8C)
    static let canvas = Color(light: 0xFFFFFF, dark: 0x1C1C1C)
    static let side = Color(light: 0xF2F2F2, dark: 0x262626)
    static let field = Color(light: 0xF2F2F2, dark: 0x2B2B2B)
    static let primaryText = Color(light: 0x000000, dark: 0xF5F5F5)
    static let secondaryText = Color(light: 0x616161, dark: 0xA6A6A6)
    static let line = Color(light: 0xD6D6D6, dark: 0x454545)
}

enum Numerals {
    struct Fit {
        var font: Font
        var descent: CGFloat
    }

    /// Anybody in black weight, with its width axis set so the digits fill `width` at the given height.
    static func fit(_ text: String, width: CGFloat, height: CGFloat) -> Fit {
        let capRatio = CTFontGetCapHeight(ctFont(size: 100, axis: 100)) / 100
        var size = height / capRatio
        var low: CGFloat = 50, high: CGFloat = 150
        for _ in 0..<8 {
            let middle = (low + high) / 2
            if measure(text, ctFont(size: size, axis: middle)) > width { high = middle } else { low = middle }
        }
        // Long streaks run out of axis, so they shrink instead.
        let used = measure(text, ctFont(size: size, axis: low))
        if used > width { size *= width / used }
        let font = ctFont(size: size, axis: low)
        return Fit(font: Font(font), descent: CTFontGetDescent(font) + CTFontGetLeading(font))
    }

    private static func ctFont(size: CGFloat, axis: CGFloat) -> CTFont {
        let axes: [Int: CGFloat] = [0x7767_6874: 900, 0x7764_7468: axis] // wght, wdth
        return CTFontCreateWithFontDescriptor(CTFontDescriptorCreateWithAttributes([
            kCTFontFamilyNameAttribute: "Anybody",
            kCTFontVariationAttribute: axes,
        ] as CFDictionary), size, nil)
    }

    private static func measure(_ text: String, _ font: CTFont) -> CGFloat {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        return CTLineGetTypographicBounds(line, nil, nil, nil)
    }
}

struct BoardButtonStyle: ButtonStyle {
    /// For a button sitting on a solid fill.
    var isReversed = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(isReversed ? Color.fill : Color.onFill)
            .padding(.horizontal, 14)
            .frame(height: 28)
            .background((isReversed ? Color.onFill : Color.fill).opacity(isEnabled ? 1 : 0.4), in: .rect(cornerRadius: 6))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// The tick box. It shares its shape with a year graph square.
struct TickBox: View {
    let isDone: Bool
    var isMissed = false
    var size: CGFloat = 22

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.22)
            .fill(isDone ? Color.fill : .clear)
            .strokeBorder(isDone ? .clear : Color.secondaryText.opacity(isMissed ? 0.4 : 0.8), lineWidth: 1.5)
            .overlay {
                if isDone || isMissed {
                    Image(systemName: isDone ? "checkmark" : "minus")
                        .font(.system(size: size * 0.55, weight: .heavy))
                        .foregroundStyle(isDone ? Color.onFill : Color.secondaryText)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                }
            }
            .frame(width: size, height: size)
            .contentShape(.rect)
    }
}

enum Words {
    private static func format(_ day: Day, _ template: String) -> String {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate(template)
        return f.string(from: day.date(minutes: 720))
    }

    static func time(_ minutes: Int) -> String {
        Day(2026, 1, 1).date(minutes: minutes).formatted(date: .omitted, time: .shortened)
    }
    static func long(_ day: Day) -> String { format(day, "EEEEMMMMdyyyy") }
    static func short(_ day: Day) -> String { format(day, "MMMdyyyy") }
    /// January carries the year, so the graph shows where one ends and the next begins.
    static func month(_ day: Day) -> String { format(day, day.month == 1 ? "MMMyyyy" : "MMM") }

    static func relative(_ day: Day, today: Day) -> String {
        switch day - today {
        case 0: "Today"
        case 1: "Tomorrow"
        case -1: "Yesterday"
        case 2...6: format(day, "EEEE")
        default: format(day, "EEEMMMdyyyy")
        }
    }

    static func repeats(_ weekdays: Set<Int>) -> String {
        if weekdays.count == 7 { return "Every day" }
        if weekdays == [2, 3, 4, 5, 6] { return "Weekdays" }
        if weekdays == [1, 7] { return "Weekends" }
        return orderedWeekdays.filter(weekdays.contains).map { shortWeekday($0) }.joined(separator: ", ")
    }

    static func shortWeekday(_ n: Int) -> String { Calendar.current.shortWeekdaySymbols[n - 1] }
    static var orderedWeekdays: [Int] { (0..<7).map { (Calendar.current.firstWeekday - 1 + $0) % 7 + 1 } }
}
