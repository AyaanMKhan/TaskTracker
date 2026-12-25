import SwiftUI
import TaskCore

struct YearGraph: View {
    @Environment(AppModel.self) private var model
    @State private var width: CGFloat = 700
    @State private var hovered: Day?
    /// Nil shows the last 12 months.
    @State private var year: Int?

    private let labelWidth: CGFloat = 32
    private let monthHeight: CGFloat = 18
    /// The footer row and the space around it.
    static let footerHeight: CGFloat = 32

    private struct Span {
        var start: Day
        var weeks: Int
        var days: ClosedRange<Day>
    }

    private func weekStart(_ day: Day) -> Day {
        day - (day.weekday - Calendar.current.firstWeekday + 7) % 7
    }

    private var span: Span {
        if let year {
            let first = Day(year, 1, 1), last = Day(year, 12, 31)
            let start = weekStart(first)
            return Span(start: start, weeks: (last - start) / 7 + 1, days: first...last)
        }
        let start = weekStart(model.today) - 52 * 7
        return Span(start: start, weeks: 53, days: start...model.today)
    }

    var body: some View {
        let span = span
        let pitch = (width - labelWidth) / CGFloat(span.weeks)
        VStack(alignment: .leading, spacing: 8) {
            Canvas { context, _ in draw(context, span: span, pitch: pitch) }
                .frame(height: monthHeight + pitch * 7)
                .frame(maxWidth: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .contentShape(.rect)
                .onContinuousHover { phase in
                    if case .active(let point) = phase { hovered = day(at: point, span: span, pitch: pitch) } else { hovered = nil }
                }
                .onTapGesture { point in
                    if let day = day(at: point, span: span, pitch: pitch) { model.select(day) }
                }
                .overlay(alignment: .topLeading) { tooltip(span: span, pitch: pitch) }
                .accessibilityElement()
                .accessibilityLabel("Year graph")
                .accessibilityValue(summary(span))
            footer.frame(height: 20)
        }
        .zIndex(1)
    }

    // MARK: Drawing

    private func rect(_ day: Day, span: Span, pitch: CGFloat) -> CGRect {
        let n = day - span.start
        let gap = max(2, pitch * 0.18)
        return CGRect(x: labelWidth + CGFloat(n / 7) * pitch, y: monthHeight + CGFloat(n % 7) * pitch,
                      width: pitch - gap, height: pitch - gap)
    }

    private func draw(_ context: GraphicsContext, span: Span, pitch: CGFloat) {
        let small = Font.system(size: 11, weight: .medium)
        for row in [1, 3, 5] {
            let y = rect(span.start + row, span: span, pitch: pitch).midY
            context.draw(Text(Words.shortWeekday((span.start + row).weekday)).font(small).foregroundStyle(Color.chalk),
                         at: CGPoint(x: 0, y: y), anchor: .leading)
        }
        var lastLabel = -3
        for week in 0..<span.weeks {
            let days = (0..<7).map { span.start + week * 7 + $0 }.filter(span.days.contains)
            guard let first = days.first(where: { $0.components.day == 1 }),
                  week - lastLabel >= 3, week < span.weeks - 1 else { continue }
            lastLabel = week
            context.draw(Text(Words.month(first)).font(small).foregroundStyle(Color.chalk),
                         at: CGPoint(x: labelWidth + CGFloat(week) * pitch, y: 0), anchor: .topLeading)
        }
        for ordinal in span.days.lowerBound.ordinal...span.days.upperBound.ordinal {
            let day = Day(ordinal: ordinal)
            let box = rect(day, span: span, pitch: pitch)
            let shape = Path(roundedRect: box, cornerRadius: box.width * 0.22)
            let tally = model.tallies[day] ?? DayTally()
            context.fill(shape, with: .color(.chalk.opacity(YearGraph.shade(tally.level))))
            if tally.isPerfect {
                let dot = box.width * 0.28
                context.fill(Path(ellipseIn: CGRect(x: box.midX - dot / 2, y: box.midY - dot / 2, width: dot, height: dot)),
                             with: .color(.board))
            }
            if day == model.selectedDay || day == hovered || (day == model.today && tally.done == 0) {
                context.stroke(Path(roundedRect: box.insetBy(dx: 0.75, dy: 0.75), cornerRadius: box.width * 0.2),
                               with: .color(.chalk), lineWidth: 1.5)
            }
        }
    }

    static func shade(_ level: Int) -> Double { [0.13, 0.34, 0.54, 0.76, 1][level] }

    // MARK: Pointing

    private func day(at point: CGPoint, span: Span, pitch: CGFloat) -> Day? {
        let week = Int(((point.x - labelWidth) / pitch).rounded(.down))
        let row = Int(((point.y - monthHeight) / pitch).rounded(.down))
        guard (0..<span.weeks).contains(week), (0..<7).contains(row) else { return nil }
        let day = span.start + week * 7 + row
        return span.days.contains(day) && day <= model.today ? day : nil
    }

    @ViewBuilder
    private func tooltip(span: Span, pitch: CGFloat) -> some View {
        if let hovered {
            let box = rect(hovered, span: span, pitch: pitch)
            Text(describe(hovered))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.board)
                .fixedSize()
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.chalk, in: .rect(cornerRadius: 6))
                .alignmentGuide(.leading) { d in -min(max(box.midX - d.width / 2, 0), width - d.width) }
                .alignmentGuide(.top) { d in -(box.minY - d.height - 5) }
                .allowsHitTesting(false)
        }
    }

    private func describe(_ day: Day) -> String {
        let tally = model.tallies[day] ?? DayTally()
        let date = Words.short(day)
        if tally.total == 0 { return "Nothing due on \(date)" }
        let frozen = model.streak.frozenDays.contains(day) ? ", freeze used" : ""
        return "\(tally.done) of \(tally.total) done on \(date)\(frozen)"
    }

    private func summary(_ span: Span) -> String {
        let shown = model.tallies.filter { span.days.contains($0.key) }.values
        return "\(shown.reduce(0) { $0 + $1.done }) tasks done, \(shown.filter(\.isPerfect).count) perfect days"
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 4) {
            if let first = model.tallies.keys.min(), first < weekStart(model.today) - 52 * 7 {
                Picker("Period", selection: $year) {
                    Text("Last 12 months").tag(Int?.none)
                    ForEach((first.year...model.today.year).reversed(), id: \.self) { Text(String($0)).tag(Int?.some($0)) }
                }
                .labelsHidden()
                .fixedSize()
                .environment(\.colorScheme, .dark)
            } else {
                Text(summary(span))
            }
            Spacer()
            Circle().fill(Color.board).frame(width: 4, height: 4)
                .frame(width: 11, height: 11)
                .background(Color.chalk, in: .rect(cornerRadius: 2.5))
            Text("Perfect day").padding(.trailing, 14)
            Text("Fewer").padding(.trailing, 2)
            ForEach(0..<5) { level in
                RoundedRectangle(cornerRadius: 2.5).fill(Color.chalk.opacity(YearGraph.shade(level))).frame(width: 11, height: 11)
            }
            Text("More").padding(.leading, 2)
        }
        .font(.system(size: 11, weight: .medium))
        .padding(.leading, labelWidth)
    }
}
