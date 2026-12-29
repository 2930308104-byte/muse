import Foundation
import SwiftUI
import UIKit

// 本地持久化数据
private struct PersistedData: Codable {
    var messages: [ChatMessage]
    var tasks: [TaskItem]
    var members: [Member]
    var lastSync: Date?
}

final class TeamStore: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var tasks: [TaskItem] = []
    @Published var members: [Member] = []
    @Published var lastSync: Date?
    @Published var relaySessionId = "756b22"

    let currentUserId = "boss"

    private var dataURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("teamchat-data.json")
    }

    private var attachmentsDir: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("attachments")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    init() {
        load()
    }

    var currentUser: Member {
        members.first { $0.id == currentUserId }
            ?? Member(id: "boss", name: "我（老板）", colorHex: "#6366F1", role: "老板", isOnline: true)
    }

    // MARK: - 读写

    private func load() {
        if let data = try? Data(contentsOf: dataURL),
           let decoded = try? JSONDecoder().decode(PersistedData.self, from: data) {
            messages = decoded.messages
            tasks = decoded.tasks
            members = decoded.members
            lastSync = decoded.lastSync
            return
        }
        seed()
    }

    private func save() {
        let data = PersistedData(messages: messages, tasks: tasks, members: members, lastSync: lastSync)
        if let encoded = try? JSONEncoder().encode(data) {
            try? encoded.write(to: dataURL, options: .atomic)
        }
    }

    private func seed() {
        members = [
            Member(id: "boss", name: "我（老板）", colorHex: "#6366F1", role: "老板", isOnline: true),
            Member(id: "1", name: "1号", colorHex: "#3B82F6", role: "成员", isOnline: true),
            Member(id: "2", name: "2号", colorHex: "#EC4899", role: "成员", isOnline: true),
            Member(id: "3", name: "3号", colorHex: "#F59E0B", role: "成员", isOnline: true),
            Member(id: "4", name: "4号", colorHex: "#8B5CF6", role: "成员", isOnline: true),
            Member(id: "5", name: "5号", colorHex: "#14B8A6", role: "成员", isOnline: true)
        ]
        messages = [
            ChatMessage(
                senderId: "system",
                senderName: "系统",
                text: "欢迎来到团队聊天。5 个号已通过云端中转在线，在这里发消息、派任务。",
                isSystem: true
            )
        ]
        tasks = []
        lastSync = Date()
        save()
    }

    // MARK: - 消息

    func appendMessage(_ message: ChatMessage) {
        messages.append(message)
        save()
    }

    func sendText(_ text: String, mentions: [String], quoted: ChatMessage?, imageFileName: String?) {
        let message = ChatMessage(
            senderId: currentUserId,
            senderName: currentUser.name,
            text: text,
            quotedText: quoted?.text,
            quotedSender: quoted?.senderName,
            mentions: mentions,
            imageFileName: imageFileName
        )
        appendMessage(message)
    }

    func postSystemMessage(_ text: String) {
        appendMessage(ChatMessage(senderId: "system", senderName: "系统", text: text, isSystem: true))
    }

    // MARK: - 图片

    func saveImageData(_ data: Data) -> String? {
        let fileName = UUID().uuidString + ".jpg"
        let url = attachmentsDir.appendingPathComponent(fileName)
        do {
            try data.write(to: url, options: .atomic)
            return fileName
        } catch {
            return nil
        }
    }

    func imageURL(for fileName: String) -> URL {
        attachmentsDir.appendingPathComponent(fileName)
    }

    // MARK: - 任务

    func canManage(_ task: TaskItem) -> Bool {
        currentUser.role == "老板" || task.ownerId == currentUserId
    }

    func addTask(_ task: TaskItem) {
        tasks.append(task)
        postSystemMessage("新任务《\(task.title)》已创建，负责人：\(task.ownerName)")
        save()
    }

    func upsertTask(_ task: TaskItem) {
        if let index = tasks.firstIndex(where: { $0.id == task.id }) {
            tasks[index] = task
        } else {
            tasks.append(task)
        }
        save()
    }

    func updateTaskStatus(_ task: TaskItem, to newStatus: TaskStatus) {
        guard var updated = tasks.first(where: { $0.id == task.id }) else { return }
        let old = updated.status
        updated.status = newStatus
        upsertTask(updated)
        postSystemMessage("任务《\(updated.title)》状态：\(old.rawValue) → \(newStatus.rawValue)")
    }

    func addComment(taskId: UUID, text: String) {
        guard var task = tasks.first(where: { $0.id == taskId }) else { return }
        let comment = TaskComment(authorId: currentUserId, authorName: currentUser.name, text: text)
        task.comments.append(comment)
        upsertTask(task)
    }

    func attachDeliverable(taskId: UUID, fileName: String) {
        guard var task = tasks.first(where: { $0.id == taskId }) else { return }
        task.deliverableFileNames.append(fileName)
        upsertTask(task)
    }

    /// 把一条消息转成任务，标题取消息前 20 个字
    func convertMessageToTask(_ message: ChatMessage) -> TaskItem {
        let title = String(message.text.prefix(20))
        let task = TaskItem(
            title: title.isEmpty ? "来自群聊的任务" : title,
            description: message.text,
            ownerId: currentUserId,
            ownerName: currentUser.name,
            sourceMessageId: message.id
        )
        addTask(task)
        return task
    }

    // MARK: - 中转同步

    func recordSync(at date: Date) {
        lastSync = date
        save()
    }

    func syncRelayStatus() async -> RelayStatus {
        let client = LocalRelayClient(store: self)
        return await client.syncStatus()
    }
}
