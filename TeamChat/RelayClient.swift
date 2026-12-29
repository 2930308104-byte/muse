import Foundation

// MARK: - 中转状态
struct RelayStatus: Codable {
    var sessionId: String
    var accountsOnline: Int
    var totalAccounts: Int
    var lastHeartbeat: Date?
    var mode: String
}

// MARK: - 中转客户端抽象
// v1 用本地实现（LocalRelayClient），数据存在本机；
// 后续接通云端中转时，只要换一个遵循本协议的实现即可，
// 界面代码不需要改。协议里不放任何密钥或登录凭证。
protocol RelayClient {
    var relayName: String { get }
    func fetchMembers() async -> [Member]
    func fetchMessages() async -> [ChatMessage]
    func sendMessage(_ message: ChatMessage) async throws
    func fetchTasks() async -> [TaskItem]
    func saveTask(_ task: TaskItem) async throws
    func syncStatus() async -> RelayStatus
}

// MARK: - 本地实现：数据落盘在本机，成员在线状态来自中转快照
final class LocalRelayClient: RelayClient {
    let relayName = "Colab 中转 · 本地模式"
    private let store: TeamStore

    init(store: TeamStore) {
        self.store = store
    }

    func fetchMembers() async -> [Member] {
        store.members
    }

    func fetchMessages() async -> [ChatMessage] {
        store.messages
    }

    func sendMessage(_ message: ChatMessage) async throws {
        store.appendMessage(message)
    }

    func fetchTasks() async -> [TaskItem] {
        store.tasks
    }

    func saveTask(_ task: TaskItem) async throws {
        store.upsertTask(task)
    }

    func syncStatus() async -> RelayStatus {
        let now = Date()
        let online = store.members.filter { $0.id != "boss" && $0.isOnline }.count
        store.recordSync(at: now)
        return RelayStatus(
            sessionId: store.relaySessionId,
            accountsOnline: online,
            totalAccounts: 5,
            lastHeartbeat: now,
            mode: "本地模式"
        )
    }
}
