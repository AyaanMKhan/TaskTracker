import SwiftUI
import TaskCore

struct MainWindow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 0) {
            Scoreboard()
            if let problem = model.problem {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text(problem).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("Dismiss") { model.dismissProblem() }
                }
                .font(.system(size: 13))
                .foregroundStyle(Color.primaryText)
                .padding(.horizontal, 28)
                .padding(.vertical, 10)
                .background(Color.side)
            }
            HStack(spacing: 0) {
                DayColumn()
                    .frame(maxWidth: .infinity)
                UpcomingColumn()
                    .frame(width: 300)
                    .background(Color.side)
            }
            .frame(maxHeight: .infinity)
        }
        .background(Color.canvas)
        .foregroundStyle(Color.primaryText)
        .ignoresSafeArea(edges: .top)
        .frame(minWidth: 940, minHeight: 640)
        .overlay(alignment: .bottom) {
            if let deleted = model.deleted {
                HStack(spacing: 16) {
                    Text("Deleted “\(deleted.title)”").lineLimit(1)
                    Button("Undo") { model.undoDelete() }
                        .buttonStyle(BoardButtonStyle(isReversed: true))
                }
                .font(.system(size: 13))
                .foregroundStyle(Color.onFill)
                .padding(.leading, 16)
                .padding(.trailing, 8)
                .padding(.vertical, 8)
                .background(Color.fill, in: .rect(cornerRadius: 10))
                .shadow(color: .black.opacity(0.25), radius: 12, y: 5)
                .padding(.bottom, 20)
                .task(id: deleted.title) {
                    try? await Task.sleep(for: .seconds(8))
                    if !Task.isCancelled { model.dismissDeleted() }
                }
            }
        }
    }
}
