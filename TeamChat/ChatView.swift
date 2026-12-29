import SwiftUI
import PhotosUI
import UIKit

struct ChatView: View {
    @EnvironmentObject var store: TeamStore
    @State private var draft = ""
    @State private var replyTo: ChatMessage?
    @State private var showMentionPicker = false
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var pendingImageName: String?
    @State private var showCopied = false
    @State private var showConverted = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                messageList
                if let reply = replyTo {
                    replyBanner(reply)
                }
                composer
            }
            .navigationTitle("团队聊天")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showMentionPicker = true
                    } label: {
                        Image(systemName: "at")
                    }
                }
            }
            .sheet(isPresented: $showMentionPicker) {
                MentionPickerView { member in
                    draft += "@\(member.name) "
                    showMentionPicker = false
                }
            }
            .alert("已复制", isPresented: $showCopied) {
                Button("好", role: .cancel) {}
            }
            .alert("已转为任务", isPresented: $showConverted) {
                Button("好", role: .cancel) {}
            } message: {
                Text("可以在任务板里查看和指派。")
            }
        }
    }

    // MARK: - 消息列表

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(store.messages) { message in
                        MessageRow(message: message, store: store)
                            .id(message.id)
                            .contextMenu {
                                if !message.isSystem {
                                    Button("引用回复") { replyTo = message }
                                    Button("转为任务") {
                                        _ = store.convertMessageToTask(message)
                                        showConverted = true
                                    }
                                    Button("复制") {
                                        UIPasteboard.general.string = message.text
                                        showCopied = true
                                    }
                                }
                            }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .onChange(of: store.messages.count) { _, _ in
                if let last = store.messages.last {
                    withAnimation {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
            .onAppear {
                if let last = store.messages.last {
                    proxy.scrollTo(last.id, anchor: .bottom)
                }
            }
        }
    }

    // MARK: - 引用横条

    private func replyBanner(_ message: ChatMessage) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("引用 \(message.senderName)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(message.text)
                    .font(.subheadline)
                    .lineLimit(1)
            }
            Spacer()
            Button {
                replyTo = nil
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(.secondarySystemBackground))
    }

    // MARK: - 输入框

    private var composer: some View {
        VStack(spacing: 0) {
            if pendingImageName != nil {
                HStack {
                    Image(systemName: "photo.fill")
                    Text("已选 1 张图片，随消息一起发送")
                        .font(.caption)
                    Spacer()
                    Button("移除") { pendingImageName = nil }
                        .font(.caption)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color(.secondarySystemBackground))
            }
            HStack(spacing: 8) {
                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    Image(systemName: "photo")
                        .font(.title3)
                }
                TextField("发消息给团队…", text: $draft, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                Button("发送") {
                    send()
                }
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && pendingImageName == nil)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(.systemBackground))
        }
        .onChange(of: selectedPhoto) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    pendingImageName = store.saveImageData(data)
                }
                selectedPhoto = nil
            }
        }
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty || pendingImageName != nil else { return }
        let mentions = store.members
            .map { $0.name }
            .filter { text.contains("@\($0)") }
        store.sendText(text, mentions: mentions, quoted: replyTo, imageFileName: pendingImageName)
        draft = ""
        replyTo = nil
        pendingImageName = nil
    }
}

// MARK: - @人选择
struct MentionPickerView: View {
    @EnvironmentObject var store: TeamStore
    var onPick: (Member) -> Void

    var body: some View {
        NavigationStack {
            List(store.members) { member in
                Button {
                    onPick(member)
                } label: {
                    HStack {
                        Circle()
                            .fill(Color(hex: member.colorHex))
                            .frame(width: 36, height: 36)
                            .overlay(
                                Text(String(member.name.prefix(1)))
                                    .foregroundStyle(.white)
                                    .bold()
                            )
                        Text(member.name)
                        Spacer()
                        Text(member.role)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("选择要 @ 的人")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - 单条消息
struct MessageRow: View {
    var message: ChatMessage
    @ObservedObject var store: TeamStore

    private var isOwn: Bool { message.senderId == store.currentUserId }

    var body: some View {
        if message.isSystem {
            Text(message.text)
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .frame(maxWidth: .infinity)
        } else {
            HStack(alignment: .bottom, spacing: 8) {
                if isOwn { Spacer(minLength: 40) }
                if !isOwn {
                    avatar(for: message.senderId, name: message.senderName)
                }
                VStack(alignment: isOwn ? .trailing : .leading, spacing: 4) {
                    if !isOwn {
                        Text(message.senderName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        if let quoted = message.quotedText {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(message.quotedSender ?? "")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Text(quoted)
                                    .font(.caption)
                                    .lineLimit(2)
                            }
                            .padding(6)
                            .background(Color.black.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        if let imageName = message.imageFileName,
                           let uiImage = UIImage(contentsOfFile: store.imageURL(for: imageName).path) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 220, maxHeight: 220)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        if !message.text.isEmpty {
                            messageText(message)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(isOwn ? Color.accentColor : Color(.secondarySystemBackground))
                    .foregroundStyle(isOwn ? Color.white : Color.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    Text(DateText.chatTime(message.createdAt))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                if !isOwn { Spacer(minLength: 40) }
            }
        }
    }

    private func avatar(for senderId: String, name: String) -> some View {
        let member = store.members.first { $0.id == senderId }
        return Circle()
            .fill(Color(hex: member?.colorHex ?? "#9CA3AF"))
            .frame(width: 32, height: 32)
            .overlay(
                Text(String(name.prefix(1)))
                    .foregroundStyle(.white)
                    .font(.caption)
                    .bold()
            )
    }

    private func messageText(_ message: ChatMessage) -> Text {
        if message.mentions.isEmpty {
            return Text(message.text)
        }
        var result = Text("")
        let words = message.text.split(separator: " ", omittingEmptySubsequences: false)
        for (index, word) in words.enumerated() {
            let token = String(word)
            if token.hasPrefix("@"),
               message.mentions.contains(String(token.dropFirst())) {
                result = result + Text(token).bold().foregroundStyle(Color.yellow)
            } else {
                result = result + Text(token)
            }
            if index < words.count - 1 {
                result = result + Text(" ")
            }
        }
        return result
    }
}
