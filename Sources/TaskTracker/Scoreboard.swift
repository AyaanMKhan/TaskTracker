import SwiftUI
import TaskCore

/// The black band: the streak, what today needs, and the year.
struct Scoreboard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isFlashing = false
    @State private var height: CGFloat = 220

    var body: some View {
        HStack(alignment: .top, spacing: 32) {
            numeral
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("day streak").font(.system(size: 22, weight: .bold))
                        Text(sentence).font(.system(size: 14))
                    }
                    Spacer()
                    record
                }
                YearGraph()
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .foregroundStyle(Color.chalk)
        .padding(.top, 40)
        .padding(.horizontal, 28)
        .padding(.bottom, 22)
        .background(Color.board)
    }

    private var numeral: some View {
        // Spans from the top of "day streak" to the bottom row of the graph.
        let tall = max(120, height - 6 - YearGraph.footerHeight)
        let fit = Numerals.fit(String(model.streak.current), width: 212, height: tall)
        return Text(String(model.streak.current))
            .font(fit.font)
            .fixedSize()
            .contentTransition(reduceMotion ? .identity : .numericText(value: Double(model.streak.current)))
            .foregroundStyle(isFlashing ? Color.board : Color.chalk)
            .offset(y: fit.descent)
            .frame(width: 212, height: tall, alignment: .bottomLeading)
            .background {
                RoundedRectangle(cornerRadius: 12).fill(isFlashing ? Color.chalk : .clear).padding(-12)
            }
            .padding(.top, 6)
            .animation(.snappy(duration: 0.45), value: model.streak.current)
            .accessibilityLabel("\(model.streak.current) day streak")
            .onChange(of: model.perfectMoments) {
                // One flash, like a board lighting up on a score.
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: 0.12)) { isFlashing = true }
                Task {
                    try? await Task.sleep(for: .seconds(0.9))
                    withAnimation(.easeOut(duration: 0.4)) { isFlashing = false }
                }
            }
    }

    private var sentence: String {
        let tally = model.todayTally
        let left = tally.total - tally.done
        let streak = model.streak.current
        if tally.total == 0 {
            return streak > 0 ? "Nothing is due today, so your streak is safe." : "Add a task and finish it today to start a streak."
        }
        if left == 0 { return "Everything is done today." }
        let tasks = "\(left) \(left == 1 ? "task" : "tasks")"
        return streak > 0 ? "Finish \(tasks) today to make it \(streak + 1)." : "Finish \(tasks) today to start a streak."
    }

    private var record: some View {
        let held = model.streak.freezes
        return HStack(spacing: 18) {
            HStack(spacing: 5) {
                ForEach(0..<Streak.maxFreezes, id: \.self) { i in
                    Image(systemName: "snowflake")
                        .font(.system(size: 13, weight: .bold))
                        .opacity(i < held ? 1 : 0.3)
                }
                Text("\(held) \(held == 1 ? "freeze" : "freezes")")
            }
            .help("A freeze saves your streak when you miss a day. You earn one for every \(Streak.daysPerFreeze) perfect days and can hold \(Streak.maxFreezes).")
            Text("Best \(model.streak.longest)")
                .help("Your longest streak")
        }
        .font(.system(size: 13, weight: .semibold))
        .monospacedDigit()
        .padding(.top, 5)
    }
}
