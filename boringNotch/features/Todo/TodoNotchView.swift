//
//  TodoNotchView.swift
//  notchX
//
//  Compact task list shown as a tab inside the open notch.
//

import Defaults
import SwiftUI

struct TodoNotchView: View {
    @ObservedObject private var store = TodoStore.shared
    @Default(.todoHideCompleted) private var hideCompleted
    @ObservedObject private var themeStore = ThemeStore.shared
    @State private var draft = ""
    @FocusState private var fieldFocused: Bool

    private var visibleItems: [TodoItem] {
        hideCompleted ? store.sortedItems.filter { !$0.isDone } : store.sortedItems
    }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            summary
                .frame(width: 150)
            VStack(spacing: 6) {
                addField
                list
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .allowsNotchKeyboardInput()
    }

    // MARK: Summary

    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Tasks")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            ProgressRing(progress: progress, accent: .notchAccent)
                .frame(width: 54, height: 54)
                .overlay {
                    Text("\(store.remainingCount)")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                }
            Text(store.remainingCount == 0 ? "All clear" : "\(store.remainingCount) left")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.6))
            if store.completedCount > 0 {
                Button("Clear done") {
                    withAnimation(.smooth) { store.clearCompleted() }
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(Color.notchAccent)
            }
        }
    }

    private var progress: Double {
        store.items.isEmpty ? 0 : Double(store.completedCount) / Double(store.items.count)
    }

    // MARK: Input

    private var addField: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus.circle.fill")
                .foregroundStyle(Color.notchAccent)
            TextField("Add a task…", text: $draft)
                .textFieldStyle(.plain)
                .font(.system(size: 13, design: .rounded))
                .foregroundStyle(.white)
                .focused($fieldFocused)
                .onSubmit(submit)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.white.opacity(fieldFocused ? 0.14 : 0.08), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { fieldFocused = true }
    }

    private func submit() {
        withAnimation(.smooth) { store.add(draft) }
        draft = ""
        fieldFocused = true
    }

    // MARK: List

    @ViewBuilder
    private var list: some View {
        if visibleItems.isEmpty {
            VStack(spacing: 4) {
                Text(store.items.isEmpty ? "Nothing planned yet" : "Everything's done ✨")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 2) {
                    ForEach(visibleItems) { item in
                        TodoRow(item: item)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

private struct TodoRow: View {
    let item: TodoItem
    @ObservedObject private var themeStore = ThemeStore.shared
    @ObservedObject private var timer = PomodoroManager.shared
    @State private var hovering = false

    private var isFocused: Bool { timer.focusTaskID == item.id }

    var body: some View {
        HStack(spacing: 8) {
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    TodoStore.shared.toggle(item.id)
                }
            } label: {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(item.isDone ? Color.notchAccent : .white.opacity(0.5))
                    .symbolEffect(.bounce, value: item.isDone)
            }
            .buttonStyle(.plain)

            Text(item.title)
                .font(.system(size: 13, design: .rounded))
                .strikethrough(item.isDone, color: .white.opacity(0.4))
                .foregroundStyle(item.isDone ? .white.opacity(0.4) : .white)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let count = item.pomodoros, count > 0 {
                Text("🍅\(count)")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.6))
                    .help("\(count) pomodoros on this task")
            }

            if isFocused && timer.isRunning {
                Image(systemName: "timer")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.notchAccent)
                    .symbolEffect(.pulse)
            }

            if hovering && !item.isDone {
                Button {
                    timer.focus(on: item.id)
                    withAnimation(.smooth) { BoringViewCoordinator.shared.currentView = .pomodoro }
                } label: {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.notchAccent)
                }
                .buttonStyle(.plain)
                .transition(.opacity)
                .help("Focus on this task")
            }

            if hovering {
                Button {
                    withAnimation(.smooth) { TodoStore.shared.delete(item.id) }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.5))
                }
                .buttonStyle(.plain)
                .transition(.opacity)
                .help("Delete task")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.white.opacity(hovering ? 0.06 : (isFocused ? 0.08 : 0)), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .animation(.smooth(duration: 0.15), value: hovering)
    }
}

/// Small circular progress ring used by Tasks.
struct ProgressRing: View {
    var progress: Double
    var accent: Color
    var lineWidth: CGFloat = 5

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.12), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, progress))
                .stroke(accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.smooth, value: progress)
        }
    }
}
