import SwiftUI

struct MembersView: View {
    @EnvironmentObject var store: TeamStore
    @State private var relayStatus: RelayStatus?
    @State private var isSyncing = false
    @State private var syncError: String?

    var body: some View {
        NavigationStack {
            List {
                Section("云端中转") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Colab 会话")
                            Spacer()
                            Text(store.relaySessionId)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        HStack {
                            Text("在线账号")
                            Spacer()
                            Text("\(onlineCount) / 5")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        HStack {
                            Text("模式")
                            Spacer()
                            Text(relayStatus?.mode ?? "本地模式")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        HStack {
                            Text("上次同步")
                            Spacer()
                            Text(store.lastSync.map { DateText.full($0) } ?? "未同步")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Button {
                            Task {
                                isSyncing = true
                                syncError = nil
                                relayStatus = await store.syncRelayStatus()
                                isSyncing = false
                            }
                        } label: {
                            if isSyncing {
                                ProgressView()
                            } else {
                                Text("同步状态")
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(isSyncing)
                        if let syncError {
                            Text(syncError)
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("成员") {
                    ForEach(store.members) { member in
                        HStack(spacing: 12) {
                            Circle()
                                .fill(Color(hex: member.colorHex))
                                .frame(width: 44, height: 44)
                                .overlay(
                                    Text(String(member.name.prefix(1)))
                                        .foregroundStyle(.white)
                                        .bold()
                                )
                            VStack(alignment: .leading, spacing: 2) {
                                Text(member.name)
                                    .font(.headline)
                                Text(member.role)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(member.isOnline ? Color.green : Color.gray)
                                    .frame(width: 10, height: 10)
                                Text(member.isOnline ? "在线" : "离线")
                                    .font(.caption)
                                    .foregroundStyle(member.isOnline ? .green : .secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("说明") {
                    Text("5 个号由云端中转保持在线，本机只做聊天和任务的界面。v1 为本地模式：消息和任务存在本机，联网中转接通后由 RelayClient 换成云端实现，界面不用改。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("成员")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var onlineCount: Int {
        store.members.filter { $0.id != "boss" && $0.isOnline }.count
    }
}
