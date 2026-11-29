//
//  TodayDashboard.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import Charts
import Defaults
import SwiftUI

struct TodayDashboard: View {
    @ObservedObject private var history = FocusHistory.shared
    @ObservedObject private var timer = PomodoroManager.shared
    @ObservedObject private var tasks = TodoStore.shared
    @State private var draft = ""
    /// False renders the page without a scroll view (for screenshots).
    var scrolls = true

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        if scrolls {
            ScrollView { page }
                .navigationTitle("Today")
        } else {
            page
        }
    }

    private var page: some View {
            VStack(alignment: .leading, spacing: 18) {
                header
                WeatherCard()

                LazyVGrid(columns: columns, spacing: 12) {
                    StatCard(title: "Pomodoros today", value: "\(history.todayCount)", detail: "\(history.todayMinutes) min focused", symbol: "timer", tint: Color(hex: "#FF6B5E"))
                    StatCard(title: "Streak", value: "\(history.streak)", detail: history.streak == 1 ? "day" : "days in a row", symbol: "flame.fill", tint: Color(hex: "#FF9F0A"))
                    StatCard(title: "Tasks done today", value: "\(tasksDoneToday)", detail: "\(tasks.remainingCount) still open", symbol: "checkmark.circle.fill", tint: Color(hex: "#30D158"))
                }

                timerCard
                weekRecap
                weekChart
                HStack(alignment: .top, spacing: 12) {
                    todaySessions
                    openTasks
                }
                totals
            }
            .padding(24)
    }

    private var tasksDoneToday: Int {
        tasks.items.filter { item in
            guard let done = item.completedAt else { return false }
            return Calendar.current.isDateInToday(done)
        }.count
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(greeting)
                .font(.system(size: 26, weight: .bold, design: .rounded))
            Text(Date.now.formatted(date: .complete, time: .omitted))
                .foregroundStyle(.secondary)
        }
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: return String(localized: "Good morning")
        case 12..<18: return String(localized: "Good afternoon")
        default: return String(localized: "Good evening")
        }
    }

    // MARK: Timer

    private var timerCard: some View {
        Card {
            HStack(spacing: 18) {
                ZStack {
                    ProgressRing(progress: timer.progress, accent: timer.phase.tint, lineWidth: 6)
                    TomatoBuddy(mood: timer.phase.isBreak ? .relaxed : (timer.isRunning ? .focused : .idle), size: 52)
                }
                .frame(width: 84, height: 84)

                VStack(alignment: .leading, spacing: 4) {
                    Text(timer.phase.title)
                        .font(.headline)
                        .foregroundStyle(timer.phase.tint)
                    Text(timer.formattedRemaining)
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                    Text("Session \(min(timer.completedInCycle + 1, timer.sessionsBeforeLongBreak)) of \(timer.sessionsBeforeLongBreak) before a long break")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(spacing: 8) {
                    Button {
                        timer.toggle()
                    } label: {
                        Label(timer.isRunning ? "Pause" : "Start focus", systemImage: timer.isRunning ? "pause.fill" : "play.fill")
                            .frame(minWidth: 110)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(timer.phase.tint)
                    .controlSize(.large)
                    HStack {
                        Button("Reset") { timer.reset() }
                        Button("Skip") { timer.skip() }
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    // MARK: Weekly recap

    private var weekRecap: some View {
        let week = history.weekSummary()
        return Card {
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("This week").font(.headline)
                    Text(week.hoursText)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                    if let trend = week.trendPercent {
                        Label(trend >= 0 ? "\(trend)% more than last week" : "\(-trend)% less than last week",
                              systemImage: trend >= 0 ? "arrow.up.right" : "arrow.down.right")
                            .font(.caption)
                            .foregroundStyle(trend >= 0 ? .green : .orange)
                    } else {
                        Text("Since \(week.start.formatted(.dateTime.weekday(.wide)))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    Label(week.activeDays == 1 ? "\(week.count) pomodoros on 1 day" : "\(week.count) pomodoros on \(week.activeDays) days",
                          systemImage: "timer")
                    if let best = week.bestDay {
                        Label("Best: \(best.date.formatted(.dateTime.weekday(.wide))) · \(best.minutes) min", systemImage: "trophy")
                    }
                    if let top = week.topTask {
                        Label("Most focused task: \(top.title) (\(top.count))", systemImage: "checklist")
                            .lineLimit(1)
                    }
                }
                .font(.callout)
                Spacer(minLength: 0)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Chart

    private var weekChart: some View {
        let days = history.recentDays(7)
        return Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Last 7 days").font(.headline)
                    Spacer()
                    Text("\(days.reduce(0) { $0 + $1.count }) pomodoros · \(days.reduce(0) { $0 + $1.minutes }) min")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Chart(days) { day in
                    BarMark(
                        x: .value("Day", day.date, unit: .day),
                        y: .value("Pomodoros", day.count)
                    )
                    .foregroundStyle(Calendar.current.isDateInToday(day.date) ? Color(hex: "#FF6B5E") : Color(hex: "#FF6B5E").opacity(0.45))
                    .cornerRadius(5)
                    .annotation(position: .top) {
                        if day.count > 0 {
                            Text("\(day.count)").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 3))
                }
                .chartYScale(domain: 0...max(4, (days.map(\.count).max() ?? 0) + 1))
                .frame(height: 150)
            }
        }
    }

    // MARK: Lists

    private var todaySessions: some View {
        let sessions = history.sessions(on: Date()).reversed()
        return Card {
            VStack(alignment: .leading, spacing: 8) {
                Text("Today's sessions").font(.headline)
                if sessions.isEmpty {
                    Text("No focus sessions yet. Start one above!")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(sessions.prefix(8))) { session in
                        HStack {
                            Text("🍅")
                            Text("\(session.start.formatted(date: .omitted, time: .shortened)) – \(session.end.formatted(date: .omitted, time: .shortened))")
                                .monospacedDigit()
                            Spacer()
                            Text("\(session.minutes) min").foregroundStyle(.secondary)
                        }
                        .font(.callout)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var openTasks: some View {
        let open = tasks.sortedItems.filter { !$0.isDone }
        return Card {
            VStack(alignment: .leading, spacing: 8) {
                Text("Up next").font(.headline)
                HStack {
                    TextField("Add a task", text: $draft)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit(addTask)
                    Button("Add", action: addTask)
                        .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                if open.isEmpty {
                    Text("Nothing open. Enjoy the calm ✨")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(open.prefix(6))) { item in
                        Toggle(isOn: Binding(get: { item.isDone }, set: { _ in withAnimation { tasks.toggle(item.id) } })) {
                            Text(item.title).lineLimit(1)
                        }
                        .toggleStyle(.checkbox)
                    }
                    if open.count > 6 {
                        Text("+\(open.count - 6) more").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func addTask() {
        tasks.add(draft)
        draft = ""
    }

    // MARK: Totals

    private var totals: some View {
        HStack(spacing: 18) {
            Label("\(history.totalCount) pomodoros all time", systemImage: "sum")
            Label("\(formatHours(history.totalMinutes)) focused", systemImage: "hourglass")
            if let best = history.bestDay {
                Label("Best day: \(best.count) on \(best.date.formatted(.dateTime.month(.abbreviated).day()))", systemImage: "trophy")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private func formatHours(_ minutes: Int) -> String {
        minutes < 60 ? String(localized: "\(minutes) min") : String(localized: "\(String(format: "%.1f", Double(minutes) / 60)) h")
    }
}

private struct StatCard: View {
    let title: LocalizedStringKey
    let value: String
    let detail: LocalizedStringKey
    let symbol: String
    let tint: Color

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Label(title, systemImage: symbol)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(tint)
                Text(value)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(16)
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(.separator.opacity(0.5), lineWidth: 0.5)
            }
    }
}
