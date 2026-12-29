import SwiftUI
import PhotosUI
import UIKit

struct TasksView: View {
    @EnvironmentObject var store: TeamStore
    @State private var filter: TaskStatus? = nil
    @State private var showNewTask = false

    private var filteredTasks: [TaskItem] {
        let all = store.tasks.sorted { $0.createdAt > $1.createdAt }
        guard let filter else { return all }
        return all.filter { $0.status == filter }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("状态筛选", selection: $filter) {
                    Text("全部").tag(nil as TaskStatus?)
                    ForEach(TaskStatus.allCases, id: \.self) { status in
                        Text(status.rawValue).tag(status as TaskStatus?)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                if filteredTasks.isEmpty {
                    ContentUnavailableView(
                        "暂无任务",
                        systemImage: "checklist",
                        description: Text("点右上角新建任务，或在聊天里长按一条消息转为任务。")
                    )
                } else {
                    List(filteredTasks) { task in
                        NavigationLink {
                            TaskDetailView(task: task)
                        } label: {
                            TaskRow(task: task)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("任务板")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showNewTask = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showNewTask) {
                NewTaskView()
            }
        }
    }
}

struct TaskRow: View {
    var task: TaskItem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(task.title)
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                Text(task.status.rawValue)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(statusColor.opacity(0.15))
                    .foregroundStyle(statusColor)
                    .clipShape(Capsule())
            }
            HStack(spacing: 8) {
                Text(task.ownerName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(task.priority.rawValue)
                    .font(.caption)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(priorityColor.opacity(0.15))
                    .foregroundStyle(priorityColor)
                    .clipShape(Capsule())
                if !task.projectTag.isEmpty {
                    Text(task.projectTag)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if let deadline = task.deadline {
                    Text("截止 " + DateText.day(deadline))
                        .font(.caption)
                        .foregroundStyle(deadline < Date() && !task.status.isTerminal ? .red : .secondary)
                }
            }
            if !task.description.isEmpty {
                Text(task.description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }

    private var statusColor: Color {
        switch task.status {
        case .pending: return .gray
        case .inProgress: return .blue
        case .waitingConfirm: return .orange
        case .waitingAccept: return .purple
        case .done: return .green
        case .cancelled: return .red
        }
    }

    private var priorityColor: Color {
        switch task.priority {
        case .low: return .gray
        case .normal: return .blue
        case .high: return .orange
        case .urgent: return .red
        }
    }
}

// MARK: - 任务详情
struct TaskDetailView: View {
    @EnvironmentObject var store: TeamStore
    var task: TaskItem
    @State private var commentDraft = ""
    @State private var selectedPhoto: PhotosPickerItem?

    private var liveTask: TaskItem {
        store.tasks.first { $0.id == task.id } ?? task
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                statusSection
                if liveTask.status == .waitingAccept {
                    acceptSection
                }
                deliverablesSection
                commentsSection
            }
            .padding(16)
        }
        .navigationTitle("任务详情")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: selectedPhoto) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let fileName = store.saveImageData(data) {
                    store.attachDeliverable(taskId: liveTask.id, fileName: fileName)
                }
                selectedPhoto = nil
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(liveTask.title)
                .font(.title3)
                .bold()
            if !liveTask.description.isEmpty {
                Text(liveTask.description)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 12) {
                Label(liveTask.ownerName, systemImage: "person.fill")
                if let deadline = liveTask.deadline {
                    Label(DateText.day(deadline), systemImage: "calendar")
                }
                if !liveTask.projectTag.isEmpty {
                    Label(liveTask.projectTag, systemImage: "tag.fill")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("状态：\(liveTask.status.rawValue)")
                .font(.headline)
            if store.canManage(liveTask), let next = liveTask.status.next {
                Button("推进到「\(next.rawValue)」") {
                    store.updateTaskStatus(liveTask, to: next)
                }
                .buttonStyle(.borderedProminent)
            }
            if store.canManage(liveTask), !liveTask.status.isTerminal {
                Button("取消任务", role: .destructive) {
                    store.updateTaskStatus(liveTask, to: .cancelled)
                }
            }
            if !store.canManage(liveTask) {
                Text("只有负责人或老板可以改状态。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var acceptSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("验收")
                .font(.headline)
            Text("任务已提交验收，请检查交付物后决定。")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 12) {
                Button("验收通过") {
                    store.updateTaskStatus(liveTask, to: .done)
                }
                .buttonStyle(.borderedProminent)
                Button("打回重做") {
                    store.updateTaskStatus(liveTask, to: .inProgress)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private var deliverablesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("交付物")
                .font(.headline)
            if liveTask.deliverableFileNames.isEmpty {
                Text("完成任务时请附上交付物：文件、链接截图或照片。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(liveTask.deliverableFileNames, id: \.self) { fileName in
                            if let uiImage = UIImage(contentsOfFile: store.imageURL(for: fileName).path) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 100, height: 100)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }
                }
            }
            PhotosPicker(selection: $selectedPhoto, matching: .images) {
                Label("添加交付物图片", systemImage: "photo.badge.plus")
            }
            .buttonStyle(.bordered)
        }
    }

    private var commentsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("进度汇报")
                .font(.headline)
            if liveTask.comments.isEmpty {
                Text("还没有进度汇报。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(liveTask.comments) { comment in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(comment.authorName)
                            .font(.caption)
                            .bold()
                        Spacer()
                        Text(DateText.chatTime(comment.createdAt))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Text(comment.text)
                        .font(.subheadline)
                }
                .padding(10)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            HStack {
                TextField("写进度汇报…", text: $commentDraft)
                    .textFieldStyle(.roundedBorder)
                Button("发送") {
                    let text = commentDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !text.isEmpty else { return }
                    store.addComment(taskId: liveTask.id, text: text)
                    commentDraft = ""
                }
                .disabled(commentDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }
}

// MARK: - 新建任务
struct NewTaskView: View {
    @EnvironmentObject var store: TeamStore
    @Environment(\.dismiss) var dismiss
    @State private var title = ""
    @State private var description = ""
    @State private var ownerId = "boss"
    @State private var priority: TaskPriority = .normal
    @State private var hasDeadline = false
    @State private var deadline = Date()
    @State private var projectTag = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("任务") {
                    TextField("标题", text: $title)
                    TextField("描述", text: $description, axis: .vertical)
                        .lineLimit(3...6)
                }
                Section("指派") {
                    Picker("负责人", selection: $ownerId) {
                        ForEach(store.members) { member in
                            Text(member.name).tag(member.id)
                        }
                    }
                    Picker("优先级", selection: $priority) {
                        ForEach(TaskPriority.allCases, id: \.self) { value in
                            Text(value.rawValue).tag(value)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                Section("时间与标签") {
                    Toggle("设置截止时间", isOn: $hasDeadline)
                    if hasDeadline {
                        DatePicker("截止时间", selection: $deadline, displayedComponents: .date)
                    }
                    TextField("项目标签（可选）", text: $projectTag)
                }
            }
            .navigationTitle("新建任务")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("创建") {
                        let owner = store.members.first { $0.id == ownerId } ?? store.currentUser
                        let task = TaskItem(
                            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            description: description,
                            ownerId: owner.id,
                            ownerName: owner.name,
                            priority: priority,
                            deadline: hasDeadline ? deadline : nil,
                            projectTag: projectTag.trimmingCharacters(in: .whitespacesAndNewlines)
                        )
                        store.addTask(task)
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
