import Foundation

// MARK: - 任务状态
// 流转：待处理 → 进行中 → 等待确认 → 待验收 → 已完成（另有已取消）
enum TaskStatus: String, Codable, CaseIterable {
    case pending = "待处理"
    case inProgress = "进行中"
    case waitingConfirm = "等待确认"
    case waitingAccept = "待验收"
    case done = "已完成"
    case cancelled = "已取消"

    var next: TaskStatus? {
        switch self {
        case .pending: return .inProgress
        case .inProgress: return .waitingConfirm
        case .waitingConfirm: return .waitingAccept
        case .waitingAccept: return .done
        case .done, .cancelled: return nil
        }
    }

    var isTerminal: Bool { self == .done || self == .cancelled }
}

enum TaskPriority: String, Codable, CaseIterable {
    case low = "低"
    case normal = "中"
    case high = "高"
    case urgent = "紧急"
}

// MARK: - 成员
struct Member: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var colorHex: String
    var role: String
    var isOnline: Bool
}

// MARK: - 聊天消息
struct ChatMessage: Identifiable, Codable, Hashable {
    var id: UUID
    var senderId: String
    var senderName: String
    var text: String
    var createdAt: Date
    var quotedText: String?
    var quotedSender: String?
    var mentions: [String]
    var imageFileName: String?
    var isSystem: Bool

    init(
        id: UUID = UUID(),
        senderId: String,
        senderName: String,
        text: String,
        createdAt: Date = Date(),
        quotedText: String? = nil,
        quotedSender: String? = nil,
        mentions: [String] = [],
        imageFileName: String? = nil,
        isSystem: Bool = false
    ) {
        self.id = id
        self.senderId = senderId
        self.senderName = senderName
        self.text = text
        self.createdAt = createdAt
        self.quotedText = quotedText
        self.quotedSender = quotedSender
        self.mentions = mentions
        self.imageFileName = imageFileName
        self.isSystem = isSystem
    }
}

// MARK: - 任务评论（进度时间线）
struct TaskComment: Identifiable, Codable, Hashable {
    var id: UUID
    var authorId: String
    var authorName: String
    var text: String
    var createdAt: Date

    init(id: UUID = UUID(), authorId: String, authorName: String, text: String, createdAt: Date = Date()) {
        self.id = id
        self.authorId = authorId
        self.authorName = authorName
        self.text = text
        self.createdAt = createdAt
    }
}

// MARK: - 任务
struct TaskItem: Identifiable, Codable, Hashable {
    var id: UUID
    var title: String
    var description: String
    var ownerId: String
    var ownerName: String
    var priority: TaskPriority
    var deadline: Date?
    var projectTag: String
    var status: TaskStatus
    var createdAt: Date
    var comments: [TaskComment]
    var deliverableFileNames: [String]
    var sourceMessageId: UUID?

    init(
        id: UUID = UUID(),
        title: String,
        description: String,
        ownerId: String,
        ownerName: String,
        priority: TaskPriority = .normal,
        deadline: Date? = nil,
        projectTag: String = "",
        status: TaskStatus = .pending,
        createdAt: Date = Date(),
        comments: [TaskComment] = [],
        deliverableFileNames: [String] = [],
        sourceMessageId: UUID? = nil
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.ownerId = ownerId
        self.ownerName = ownerName
        self.priority = priority
        self.deadline = deadline
        self.projectTag = projectTag
        self.status = status
        self.createdAt = createdAt
        self.comments = comments
        self.deliverableFileNames = deliverableFileNames
        self.sourceMessageId = sourceMessageId
    }
}
