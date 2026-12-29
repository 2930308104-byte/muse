import SwiftUI

@main
struct TeamChatApp: App {
    @StateObject private var store = TeamStore()

    var body: some Scene {
        WindowGroup {
            TabView {
                ChatView()
                    .tabItem {
                        Label("聊天", systemImage: "message.fill")
                    }
                TasksView()
                    .tabItem {
                        Label("任务板", systemImage: "checklist")
                    }
                MembersView()
                    .tabItem {
                        Label("成员", systemImage: "person.2.fill")
                    }
            }
            .environmentObject(store)
        }
    }
}
