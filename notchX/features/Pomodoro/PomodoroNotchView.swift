//
//  PomodoroNotchView.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import Defaults
import SwiftUI

struct PomodoroNotchView: View {
    @ObservedObject private var timer = PomodoroManager.shared
    @ObservedObject private var history = FocusHistory.shared

    var body: some View {
        HStack(spacing: 22) {
            ZStack {
                ProgressRing(progress: timer.progress, accent: timer.phase.tint, lineWidth: 7)
                TomatoBuddy(mood: mood, size: 74)
            }
            .frame(width: 118, height: 118)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Text(timer.phase.title)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(timer.phase.tint)
                    SessionDots(done: timer.completedInCycle, total: timer.sessionsBeforeLongBreak, tint: timer.phase.tint)
                    TaskPicker()
                }

                Text(timer.formattedRemaining)
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.smooth(duration: 0.2), value: timer.formattedRemaining)

                HStack(spacing: 10) {
                    PomodoroButton(systemImage: timer.isRunning ? "pause.fill" : "play.fill", prominent: true, tint: timer.phase.tint) {
                        timer.toggle()
                    }
                    .help(timer.isRunning ? "Pause" : "Start")
                    PomodoroButton(systemImage: "arrow.counterclockwise", tint: timer.phase.tint) {
                        timer.reset()
                    }
                    .help("Restart this session")
                    PomodoroButton(systemImage: "forward.end.fill", tint: timer.phase.tint) {
                        timer.skip()
                    }
                    .help("Skip to next")
                    Spacer(minLength: 0)
                    if isRecapDay {
                        WeeklyRecapBadge(summary: history.weekSummary())
                    } else {
                        TodayFocusBadge(count: history.todayCount, minutes: history.todayMinutes, streak: history.streak)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var isRecapDay: Bool {
        Defaults[.showWeeklySummary]
            && Calendar.current.component(.weekday, from: Date()) == Defaults[.weeklySummaryWeekday]
    }

    private var mood: TomatoBuddy.Mood {
        if timer.phase.isBreak { return .relaxed }
        return timer.isRunning ? .focused : .idle
    }
}

/// Shows the task being focused on, or lets you pick one.
private struct TaskPicker: View {
    @ObservedObject private var timer = PomodoroManager.shared
    @ObservedObject private var tasks = TodoStore.shared

    var body: some View {
        let open = tasks.sortedItems.filter { !$0.isDone }
        Menu {
            ForEach(open.prefix(12)) { item in
                Button(item.title) { timer.focusTaskID = item.id }
            }
            if timer.focusTaskID != nil {
                Divider()
                Button("No task") { timer.focusTaskID = nil }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "checklist")
                Group {
                    if let task = timer.focusTask {
                        Text(task.title)
                    } else {
                        Text(open.isEmpty ? "No tasks" : "Pick a task")
                    }
                }
                .lineLimit(1)
                .truncationMode(.tail)
            }
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(.white.opacity(timer.focusTask == nil ? 0.45 : 0.8))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(.white.opacity(0.1), in: Capsule())
            .frame(maxWidth: 200, alignment: .leading)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(open.isEmpty && timer.focusTaskID == nil)
        .help("Task you're focusing on")
    }
}

/// End-of-week recap: "This week 4.5 h · 12 🍅 · +20%".
private struct WeeklyRecapBadge: View {
    let summary: FocusHistory.WeekSummary

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text("This week \(summary.hoursText)")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.9))
            HStack(spacing: 4) {
                Text("🍅 \(summary.count)")
                if let trend = summary.trendPercent {
                    Text(trend >= 0 ? "▲ \(trend)%" : "▼ \(-trend)%")
                        .foregroundStyle(trend >= 0 ? Color(hex: "#6EDC9A") : Color(hex: "#FF8A7A"))
                }
            }
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundStyle(.white.opacity(0.55))
        }
        .help("Your weekly focus recap")
    }
}

/// "Today: 3 · 75 min" summary with the current streak.
private struct TodayFocusBadge: View {
    let count: Int
    let minutes: Int
    let streak: Int

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 4) {
                Text("🍅")
                Text("\(count) today")
                    .contentTransition(.numericText())
            }
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .foregroundStyle(.white.opacity(0.85))
            Text(streak > 1 ? "\(minutes) min · \(streak)-day streak" : "\(minutes) min focused")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.5))
        }
        .help("Focus sessions completed today")
    }
}

private struct SessionDots: View {
    let done: Int
    let total: Int
    let tint: Color

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<total, id: \.self) { index in
                Circle()
                    .fill(index < done ? tint : .white.opacity(0.18))
                    .frame(width: 6, height: 6)
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: done)
    }
}

private struct PomodoroButton: View {
    let systemImage: String
    var prominent = false
    let tint: Color
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: prominent ? 15 : 12, weight: .bold))
                .foregroundStyle(prominent ? .black : .white)
                .frame(width: prominent ? 44 : 32, height: 32)
                .background(
                    Capsule().fill(prominent ? tint : .white.opacity(hovering ? 0.2 : 0.12))
                )
                .scaleEffect(hovering ? 1.06 : 1)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: hovering)
    }
}

/// Compact timer shown beside the closed notch while a session runs.
struct PomodoroClosedActivity: View {
    @ObservedObject private var timer = PomodoroManager.shared
    let notchHeight: CGFloat
    let notchWidth: CGFloat

    var body: some View {
        let side = max(0, notchHeight - 12)
        HStack(spacing: 0) {
            TomatoBuddy(mood: timer.phase.isBreak ? .relaxed : .focused, size: side)
                .frame(width: 52, alignment: .leading)
            Rectangle()
                .fill(.clear)
                .frame(width: notchWidth - 20)
            Text(timer.formattedRemaining)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(timer.phase.tint)
                .frame(width: 52, alignment: .trailing)
        }
        .frame(height: notchHeight, alignment: .center)
    }
}

#Preview {
    PomodoroNotchView()
        .frame(width: 600, height: 150)
        .background(.black)
}
