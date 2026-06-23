import SwiftUI
import WebKit

/**
 * HTML 内容渲染组件
 * 对应 Web 端 components/HtmlContent.tsx
 * 使用 WKWebView 渲染富文本（含图片）
 */
struct HtmlContentView: UIViewRepresentable {
    let content: String

    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        let baseURL = ImageStorage.webViewBaseURL()
        webView.loadHTMLString(wrapHtmlForWebView(content), baseURL: baseURL)
    }
}

/**
 * 用户切换器
 * 对应 Web 端 components/UserSwitcher.tsx
 */
struct UserSwitcherView: View {
    @ObservedObject var appVM: AppViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("当前账号").font(.caption).foregroundStyle(.secondary)

            if appVM.authLoading {
                ProgressView()
            } else if let user = appVM.user {
                HStack {
                    Label(user.isAdmin ? "管理员" : "访客", systemImage: user.isAdmin ? "crown.fill" : "person.fill")
                        .font(.caption)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(user.isAdmin ? Color.yellow.opacity(0.2) : Color.blue.opacity(0.15))
                        .clipShape(Capsule())
                    Text(user.username).fontWeight(.medium)
                }
            }

            Picker("切换账号", selection: Binding(
                get: { APIClient.shared.authToken },
                set: { appVM.switchToken($0) }
            )) {
                ForEach(UserConstants.userAccounts, id: \.token) { account in
                    Text(account.label).tag(account.token)
                }
            }
            .pickerStyle(.menu)
        }
        .padding()
    }
}

/**
 * 错题卡片
 * 对应 Web 端 components/WrongQuestionCard.tsx
 */
struct WrongQuestionCardView: View {
    let displayIndex: Int
    let title: String
    let difficulty: Int
    let subjectName: String?
    let typeName: String?
    let isPrivate: Bool
    let collectCount: Int?
    let source: String?
    let personalNote: String?
    let showDelete: Bool
    let showContribute: Bool
    let showCollect: Bool
    let onViewDetail: () -> Void
    let onContribute: () -> Void
    let onCollect: () -> Void
    let onDelete: () -> Void

    @State private var showDeleteConfirm = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // 标签行
            HStack {
                Text("第 \(displayIndex) 题").font(.subheadline)
                TagView(text: DifficultyConstants.labels[safe: difficulty] ?? "未知")
                if let s = subjectName { TagView(text: s, color: .purple) }
                if let t = typeName { TagView(text: t, color: .indigo) }
                Spacer()
            }

            HtmlContentView(content: title)
                .frame(minHeight: 40)

            if let note = personalNote, !note.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("个人笔记").font(.caption).fontWeight(.bold).foregroundStyle(.orange)
                    Text(note).font(.subheadline)
                }
                .padding(8)
                .background(Color.yellow.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }

            Text(isPrivate ? "来源：\(source ?? "-")" : "被收藏 \(collectCount ?? 0) 次")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack {
                Spacer()
                Button("详情", action: onViewDetail)
                if showContribute { Button("贡献", action: onContribute) }
                if showCollect { Button("划归", action: onCollect) }
                if showDelete {
                    Button("删除", role: .destructive) { showDeleteConfirm = true }
                }
            }
            .font(.subheadline)
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.06), radius: 4, y: 2)
        .confirmationDialog("确认删除", isPresented: $showDeleteConfirm) {
            Button("确认", role: .destructive, action: onDelete)
            Button("取消", role: .cancel) {}
        } message: {
            Text(isPrivate ? "删除后仅移除个人错题，不影响公共库" : "删除后仅从公共错题库移除")
        }
    }
}

/// 小型标签视图
struct TagView: View {
    let text: String
    var color: Color = .blue

    var body: some View {
        Text(text)
            .font(.caption2)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(color.opacity(0.12))
            .foregroundStyle(color)
            .clipShape(Capsule())
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
