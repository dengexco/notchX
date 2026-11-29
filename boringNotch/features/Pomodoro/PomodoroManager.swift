//
//  PomodoroManager.swift
//  notchX
//
//  Focus timer (Pomodoro). Time is tracked against an end date, so it stays exact
//  even if the timer callbacks are delayed while the Mac is busy or asleep.
//

import AppKit
import Combine
import Defaults
import SwiftUI

@MainActor
final class PomodoroManager: ObservableObject {
    static let shared = PomodoroManager()

    enum Phase: String {
        case focus, shortBreak, longBreak

        var title: String {
            switch self {
            case .focus: return "Focus"
            case .shortBreak: return "Short break"
            case .longBreak: return "Long break"
            }
        }

        var isBreak: Bool { self != .focus }

        var tint: Color {
            switch self {
            case .focus: return Color(hex: "#FF6B5E")
            case .shortBreak: return Color(hex: "#6EDC9A")
            case .longBreak: return Color(hex: "#6CB8FF")
            }
        }

        var duration: TimeInterval {
            let minutes: Int
            switch self {
            case .focus: minutes = Defaults[.pomodoroFocusMinutes]
            case .shortBreak: minutes = Defaults[.pomodoroShortBreakMinutes]
            case .longBreak: minutes = Defaults[.pomodoroLongBreakMinutes]
            }
            return TimeInterval(max(1, minutes) * 60)
        }
    }

    @Published private(set) var phase: Phase = .focus {
        didSet { FocusModeController.shared.sync(timerRunning: isRunning, phase: phase) }
    }
    @Published private(set) var remaining: TimeInterval
    @Published private(set) var isRunning = false {
        didSet { FocusModeController.shared.sync(timerRunning: isRunning, phase: phase) }
    }
    /// Focus sessions finished in the current cycle (resets after a long break).
    @Published private(set) var completedInCycle = 0
    /// Focus sessions finished today (persisted in FocusHistory).
    var completedToday: Int { FocusHistory.shared.todayCount }

    /// The task being worked on, if the user picked one.
    @Published var focusTaskID: UUID?

    var focusTask: TodoItem? { TodoStore.shared.item(focusTaskID) }

    /// Focus on a task: switches to a focus session and starts it.
    func focus(on taskID: UUID) {
        focusTaskID = taskID
        if phase != .focus {
            stopTicker()
            endDate = nil
            hasStartedPhase = false
            phase = .focus
            remaining = duration
        }
        start()
    }

    private var endDate: Date?
    private var ticker: AnyCancellable?
    private var settingsObserver: AnyCancellable?

    private init() {
        remaining = Phase.focus.duration
        // Pick up new durations while idle and untouched.
        settingsObserver = Defaults.publisher(keys: .pomodoroFocusMinutes, .pomodoroShortBreakMinutes, .pomodoroLongBreakMinutes)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in
                guard let self, !self.hasStartedPhase else { return }
                self.remaining = self.phase.duration
            }
    }

    var duration: TimeInterval { phase.duration }

    var progress: Double {
        guard duration > 0 else { return 0 }
        return min(1, max(0, 1 - remaining / duration))
    }

    var sessionsBeforeLongBreak: Int { max(1, Defaults[.pomodoroSessionsBeforeLongBreak]) }

    var formattedRemaining: String { Self.format(remaining) }

    static func format(_ time: TimeInterval) -> String {
        let total = Int(time.rounded(.up))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    // MARK: Controls

    func toggle() { isRunning ? pause() : start() }

    func start() {
        guard !isRunning else { return }
        if remaining <= 0 { remaining = duration }
        endDate = Date().addingTimeInterval(remaining)
        if !hasStartedPhase { phaseStartedAt = Date() }
        hasStartedPhase = true
        isRunning = true
        ticker = Timer.publish(every: 0.25, tolerance: 0.05, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.tick() }
    }

    func pause() {
        guard isRunning else { return }
        tick()
        guard isRunning else { return } // tick() may have finished the phase
        // `remaining` is kept, so resuming continues where we left off.
        stopTicker()
        endDate = nil
    }

    func reset() {
        stopTicker()
        endDate = nil
        hasStartedPhase = false
        remaining = duration
    }

    /// Ends the current phase now and moves to the next one.
    /// Skipping a focus session doesn't count it as a completed pomodoro.
    func skip() {
        finishPhase(completed: false)
    }

    /// Starts over from the first focus session of a new cycle.
    func resetCycle() {
        stopTicker()
        phase = .focus
        completedInCycle = 0
        endDate = nil
        hasStartedPhase = false
        remaining = duration
    }

    // MARK: Internals

    private var hasStartedPhase = false
    private var phaseStartedAt: Date?

    private func stopTicker() {
        ticker?.cancel()
        ticker = nil
        isRunning = false
    }

    private func tick() {
        guard let endDate else { return }
        remaining = max(0, endDate.timeIntervalSinceNow)
        if remaining <= 0 {
            finishPhase(completed: true)
        }
    }

    private func finishPhase(completed: Bool) {
        let wasRunning = isRunning
        let focusedSeconds = duration - remaining
        stopTicker()
        endDate = nil
        hasStartedPhase = false

        if phase == .focus {
            if completed {
                completedInCycle += 1
                let task = focusTask
                FocusHistory.shared.record(
                    start: phaseStartedAt ?? Date().addingTimeInterval(-focusedSeconds),
                    end: Date(),
                    focusedSeconds: focusedSeconds,
                    taskID: task?.id,
                    taskTitle: task?.title)
                if let task { TodoStore.shared.addPomodoro(to: task.id) }
            }
            if completed && completedInCycle >= sessionsBeforeLongBreak {
                phase = .longBreak
            } else {
                phase = .shortBreak
            }
        } else {
            if phase == .longBreak { completedInCycle = 0 }
            phase = .focus
        }
        phaseStartedAt = nil
        remaining = duration

        if completed && Defaults[.pomodoroPlaySound] {
            NSSound(named: phase.isBreak ? "Glass" : "Hero")?.play()
        }
        if wasRunning && Defaults[.pomodoroAutoStartNext] {
            start()
        }
    }
}
