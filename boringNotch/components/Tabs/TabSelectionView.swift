//
//  TabSelectionView.swift
//  boringNotch
//
//  Created by Hugo Persson on 2024-08-25.
//

import Defaults
import SwiftUI

struct TabModel: Identifiable {
    let id = UUID()
    let label: String
    let icon: String
    let view: NotchViews
}

/// Tabs shown in the open notch, based on which features are enabled.
@MainActor
func visibleNotchTabs() -> [TabModel] {
    var result = [TabModel(label: "Home", icon: "house.fill", view: .home)]
    if Defaults[.boringShelf]
        && (!ShelfStateViewModel.shared.isEmpty || BoringViewCoordinator.shared.alwaysShowTabs) {
        result.append(TabModel(label: "Shelf", icon: "tray.fill", view: .shelf))
    }
    if Defaults[.enableTodo] {
        result.append(TabModel(label: "Tasks", icon: "checklist", view: .todo))
    }
    if Defaults[.enablePomodoro] {
        result.append(TabModel(label: "Focus", icon: "timer", view: .pomodoro))
    }
    if Defaults[.enableNotesTab] {
        result.append(TabModel(label: "Notes", icon: "note.text", view: .notes))
    }
    return result
}

struct TabSelectionView: View {
    @ObservedObject var coordinator = BoringViewCoordinator.shared
    @Namespace var animation
    @Default(.enableTodo) private var enableTodo
    @Default(.enablePomodoro) private var enablePomodoro
    @Default(.enableNotesTab) private var enableNotesTab
    @ObservedObject private var themeStore = ThemeStore.shared
    var body: some View {
        HStack(spacing: 0) {
            ForEach(visibleNotchTabs()) { tab in
                    TabButton(label: tab.label, icon: tab.icon, selected: coordinator.currentView == tab.view) {
                        withAnimation(.smooth) {
                            coordinator.currentView = tab.view
                        }
                    }
                    .frame(height: 26)
                    .foregroundStyle(tab.view == coordinator.currentView ? Color.notchAccent : .gray)
                    .help(tab.label)
                    .background {
                        if tab.view == coordinator.currentView {
                            Capsule()
                                .fill(coordinator.currentView == tab.view ? Color(nsColor: .secondarySystemFill) : Color.clear)
                                .matchedGeometryEffect(id: "capsule", in: animation)
                        } else {
                            Capsule()
                                .fill(coordinator.currentView == tab.view ? Color(nsColor: .secondarySystemFill) : Color.clear)
                                .matchedGeometryEffect(id: "capsule", in: animation)
                                .hidden()
                        }
                    }
            }
        }
        .clipShape(Capsule())
    }
}

#Preview {
    BoringHeader().environmentObject(BoringViewModel())
}
