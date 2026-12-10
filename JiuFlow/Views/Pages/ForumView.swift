import SwiftUI

// MARK: - Moderation (report / block) — App Store guideline 1.2

/// Locally blocked forum authors. Keyed by server `author_id`; falls back to the display name
/// for posts from older servers that do not send one.
@MainActor
final class ForumBlockList: ObservableObject {
    static let shared = ForumBlockList()
    private static let storageKey = "forum_blocked_authors"
    @Published private(set) var blocked: Set<String>

    init(defaults: UserDefaults = .standard) {
        blocked = Set(defaults.stringArray(forKey: Self.storageKey) ?? [])
    }

    static func key(authorId: String?, displayName: String?) -> String? {
        if let a = authorId, !a.isEmpty { return a }
        if let n = displayName, !n.isEmpty { return "name:" + n }
        return nil
    }

    func isBlocked(authorId: String?, displayName: String?) -> Bool {
        // Check both keys: a user blocked by name (older server) stays hidden once ids arrive.
        if let a = authorId, !a.isEmpty, blocked.contains(a) { return true }
        if let n = displayName, !n.isEmpty, blocked.contains("name:" + n) { return true }
        return false
    }

    func block(authorId: String?, displayName: String?) {
        guard let k = Self.key(authorId: authorId, displayName: displayName) else { return }
        blocked.insert(k)
        save()
    }

    func unblockAll() {
        blocked.removeAll()
        save()
    }

    private func save() {
        UserDefaults.standard.set(Array(blocked), forKey: Self.storageKey)
    }
}

/// What the user is acting on from a ⋯ menu.
struct ForumModerationTarget: Identifiable, Equatable {
    enum Kind: String { case thread, reply }
    let kind: Kind
    let id: String
    let authorId: String?
    let displayName: String?
}

enum ForumReportReason: String, CaseIterable {
    case spam, abuse, inappropriate, other
    var label: String {
        switch self {
        case .spam: return tr("スパム・宣伝")
        case .abuse: return tr("誹謗中傷・嫌がらせ")
        case .inappropriate: return tr("不適切な内容")
        case .other: return tr("その他")
        }
    }
}

extension APIService {
    /// POST /api/v1/forum/report. Returns true when the server accepted it.
    func reportForumContent(_ target: ForumModerationTarget, reason: ForumReportReason) async -> Bool {
        guard let url = URL(string: "\(baseURL)/api/v1/forum/report") else { return false }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let t = authToken { req.setValue("Bearer \(t)", forHTTPHeaderField: "Authorization") }
        req.httpBody = try? JSONEncoder().encode([
            "target_type": target.kind.rawValue,
            "target_id": target.id,
            "reason": reason.rawValue,
        ])
        guard let (_, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse else { return false }
        return (200..<300).contains(http.statusCode)
    }
}

/// Attaches the report-reason dialog, block confirmation and result alert to a view.
struct ForumModerationModifier: ViewModifier {
    @Binding var reportTarget: ForumModerationTarget?
    @Binding var blockTarget: ForumModerationTarget?
    var onBlocked: (() -> Void)? = nil
    @EnvironmentObject var api: APIService
    @ObservedObject private var blockList = ForumBlockList.shared
    @State private var resultMessage: String?

    func body(content: Content) -> some View {
        content
            .confirmationDialog(
                tr("通報の理由を選んでください"),
                isPresented: Binding(get: { reportTarget != nil }, set: { if !$0 { reportTarget = nil } }),
                titleVisibility: .visible,
                presenting: reportTarget
            ) { target in
                ForEach(ForumReportReason.allCases, id: \.self) { reason in
                    Button(reason.label) {
                        Task {
                            let ok = await api.reportForumContent(target, reason: reason)
                            resultMessage = ok
                                ? tr("通報を受け付けました。運営が24時間以内に確認し、規約違反の投稿は削除します。")
                                : tr("通報を送信できませんでした。時間をおいてもう一度お試しください。")
                        }
                    }
                }
                Button(tr("キャンセル"), role: .cancel) {}
            }
            .alert(
                tr("このユーザーをブロックしますか？"),
                isPresented: Binding(get: { blockTarget != nil }, set: { if !$0 { blockTarget = nil } }),
                presenting: blockTarget
            ) { target in
                Button(tr("ブロック"), role: .destructive) {
                    blockList.block(authorId: target.authorId, displayName: target.displayName)
                    onBlocked?()
                }
                Button(tr("キャンセル"), role: .cancel) {}
            } message: { _ in
                Text(tr("このユーザーの投稿と返信が表示されなくなります。コミュニティ画面の右上メニューからいつでも解除できます。"))
            }
            .alert(
                tr("通報"),
                isPresented: Binding(get: { resultMessage != nil }, set: { if !$0 { resultMessage = nil } })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(resultMessage ?? "")
            }
    }
}

/// The ⋯ menu shown on a thread or reply.
struct ForumModerationMenu: View {
    let target: ForumModerationTarget
    @Binding var reportTarget: ForumModerationTarget?
    @Binding var blockTarget: ForumModerationTarget?

    var body: some View {
        Menu {
            Button(role: .destructive) { reportTarget = target } label: {
                Label(tr("通報する"), systemImage: "exclamationmark.bubble")
            }
            Button(role: .destructive) { blockTarget = target } label: {
                Label(tr("このユーザーをブロック"), systemImage: "hand.raised")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.subheadline)
                .foregroundStyle(Color.jfTextTertiary)
                .frame(width: 32, height: 28)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(tr("投稿のメニュー"))
        .accessibilityIdentifier("forumModerationMenu")
    }
}

/// Shown above every compose area: posting means agreeing to the rules.
struct ForumRulesNote: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(tr("投稿すると利用規約に同意したことになります。誹謗中傷・差別・性的な内容・宣伝などの不適切な投稿は禁止です。違反した投稿は通報により運営が削除し、投稿者は利用停止になることがあります。"))
                .font(.caption2)
                .foregroundStyle(Color.jfTextTertiary)
            Link(tr("利用規約を読む"), destination: URL(string: "https://jiuflow.com/terms")!)
                .font(.caption2.bold())
        }
        .accessibilityIdentifier("forumRulesNote")
    }
}

struct ForumView: View {
    @EnvironmentObject var api: APIService
    @State private var showNewThread = false
    @State private var selectedCategory: String?
    @ObservedObject private var blockList = ForumBlockList.shared
    @State private var reportTarget: ForumModerationTarget?
    @State private var blockTarget: ForumModerationTarget?

    private let categories = [
        ("general", tr("一般")),
        ("technique", tr("テクニック")),
        ("tournament", tr("大会")),
        ("dojo", tr("道場")),
        ("gear", tr("道具"))
    ]

    private var filteredThreads: [ForumThread] {
        let visible = api.forumThreads.filter {
            !blockList.isBlocked(authorId: $0.author_id, displayName: $0.display_name)
        }
        guard let cat = selectedCategory else { return visible }
        return visible.filter { $0.category == cat }
    }

    var body: some View {
        NavigationStack {
            Group {
                if api.isLoading && api.forumThreads.isEmpty {
                    VStack(spacing: 14) {
                        ForEach(0..<5, id: \.self) { _ in SkeletonCard(height: 80) }
                    }
                    .padding()
                } else if api.forumThreads.isEmpty {
                    EmptyStateView(
                        icon: "bubble.left.and.bubble.right",
                        title: tr("まだ投稿がありません"),
                        message: tr("最初のトピックを作成してみましょう"),
                        actionTitle: tr("新しいトピック")
                    ) {
                        showNewThread = true
                    }
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 12) {
                            // Category filter
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    FilterChip(title: tr("すべて"), isSelected: selectedCategory == nil) {
                                        selectedCategory = nil
                                    }
                                    ForEach(categories, id: \.0) { cat in
                                        FilterChip(title: cat.1, isSelected: selectedCategory == cat.0) {
                                            selectedCategory = cat.0
                                        }
                                    }
                                }
                                .padding(.horizontal, 16)
                            }
                            .padding(.vertical, 4)

                            // Threads
                            LazyVStack(spacing: 10) {
                                ForEach(filteredThreads) { thread in
                                    NavigationLink {
                                        ForumThreadDetailView(thread: thread)
                                    } label: {
                                        ForumThreadRow(thread: thread)
                                    }
                                    .contextMenu {
                                        let target = ForumModerationTarget(kind: .thread, id: thread.id, authorId: thread.author_id, displayName: thread.display_name)
                                        Button(role: .destructive) { reportTarget = target } label: {
                                            Label(tr("通報する"), systemImage: "exclamationmark.bubble")
                                        }
                                        Button(role: .destructive) { blockTarget = target } label: {
                                            Label(tr("このユーザーをブロック"), systemImage: "hand.raised")
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 20)
                        }
                    }
                }
            }
            .background(Color.jfDarkBg)
            .navigationTitle(tr("コミュニティ"))
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if !blockList.blocked.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button {
                                blockList.unblockAll()
                            } label: {
                                Label(trf("ブロックをすべて解除（%ld人）", blockList.blocked.count), systemImage: "hand.raised.slash")
                            }
                        } label: {
                            Image(systemName: "hand.raised")
                                .foregroundStyle(Color.jfTextSecondary)
                        }
                        .accessibilityLabel(tr("ブロック中のユーザー"))
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showNewThread = true
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .foregroundStyle(Color.jfRed)
                    }
                }
            }
            .modifier(ForumModerationModifier(reportTarget: $reportTarget, blockTarget: $blockTarget))
            .task {
                await api.loadForumThreads()
            }
            .refreshable {
                await api.loadForumThreads()
            }
            .sheet(isPresented: $showNewThread) {
                NavigationStack {
                    NewThreadView()
                        .environmentObject(api)
                }
            }
        }
    }
}

// MARK: - Forum Thread Row

struct ForumThreadRow: View {
    let thread: ForumThread

    private var categoryColor: Color {
        switch thread.category {
        case "technique": return .blue
        case "tournament": return .orange
        case "dojo": return .green
        case "gear": return .purple
        default: return .gray
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if thread.is_pinned == true {
                    Image(systemName: "pin.fill")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
                CategoryBadge(text: thread.categoryLabel, color: categoryColor)
                Spacer()
                Text(thread.relativeDate)
                    .font(.caption2)
                    .foregroundStyle(Color.jfTextTertiary)
            }

            Text(thread.displayTitle)
                .font(.subheadline.bold())
                .foregroundStyle(Color.jfTextPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            HStack(spacing: 12) {
                if let name = thread.display_name {
                    Label(name, systemImage: "person.circle")
                        .font(.caption)
                        .foregroundStyle(Color.jfTextTertiary)
                }
                if let replies = thread.reply_count, replies > 0 {
                    Label("\(replies)", systemImage: "bubble.left.fill")
                        .font(.caption)
                        .foregroundStyle(Color.jfTextTertiary)
                }
            }
        }
        .padding(14)
        .glassCard()
    }
}

// MARK: - Forum Thread Detail

struct ForumThreadDetailView: View {
    let thread: ForumThread
    @EnvironmentObject var api: APIService
    @State private var replies: [ForumReply] = []
    @State private var isLoadingReplies = true
    @State private var replyText = ""
    @State private var isReplying = false
    @State private var replyResult: String?
    @ObservedObject private var blockList = ForumBlockList.shared
    @State private var reportTarget: ForumModerationTarget?
    @State private var blockTarget: ForumModerationTarget?
    @Environment(\.dismiss) private var dismiss

    private var threadTarget: ForumModerationTarget {
        ForumModerationTarget(kind: .thread, id: thread.id, authorId: thread.author_id, displayName: thread.display_name)
    }

    private var visibleReplies: [ForumReply] {
        replies.filter { !blockList.isBlocked(authorId: $0.author_id, displayName: $0.display_name) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    CategoryBadge(text: thread.categoryLabel)
                    if thread.is_pinned == true {
                        Image(systemName: "pin.fill")
                            .foregroundStyle(.orange)
                    }
                    Spacer()
                    Text(thread.relativeDate)
                        .font(.caption)
                        .foregroundStyle(Color.jfTextTertiary)
                }

                Text(thread.displayTitle)
                    .font(.title2.bold())
                    .foregroundStyle(Color.jfTextPrimary)

                if let name = thread.display_name {
                    Label(name, systemImage: "person.circle")
                        .font(.caption)
                        .foregroundStyle(Color.jfTextSecondary)
                }

                Divider().background(Color.jfBorder)

                Text(thread.body ?? "")
                    .font(.body)
                    .foregroundStyle(Color.jfTextSecondary)
                    .lineSpacing(6)

                repliesSection
                replySection
            }
            .padding()
        }
        .background(Color.jfDarkBg)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ForumModerationMenu(target: threadTarget, reportTarget: $reportTarget, blockTarget: $blockTarget)
            }
        }
        .modifier(ForumModerationModifier(reportTarget: $reportTarget, blockTarget: $blockTarget) {
            // Blocking the thread author leaves nothing to read here.
            if blockList.isBlocked(authorId: thread.author_id, displayName: thread.display_name) { dismiss() }
        })
        .task { await loadReplies() }
    }

    @ViewBuilder
    private var repliesSection: some View {
        if isLoadingReplies {
            ProgressView().frame(maxWidth: .infinity)
        } else if !visibleReplies.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(trf("返信 %ld件", visibleReplies.count))
                    .font(.headline)
                    .foregroundStyle(Color.jfTextPrimary)

                ForEach(visibleReplies) { reply in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label(reply.display_name ?? tr("名無し"), systemImage: "person.circle.fill")
                                .font(.caption.bold())
                                .foregroundStyle(Color.jfTextSecondary)
                            Spacer()
                            Text(reply.relativeDate)
                                .font(.caption2)
                                .foregroundStyle(Color.jfTextTertiary)
                            ForumModerationMenu(
                                target: ForumModerationTarget(kind: .reply, id: reply.id, authorId: reply.author_id, displayName: reply.display_name),
                                reportTarget: $reportTarget,
                                blockTarget: $blockTarget
                            )
                        }
                        Text(reply.body)
                            .font(.subheadline)
                            .foregroundStyle(Color.jfTextSecondary)
                            .lineSpacing(4)
                    }
                    .padding(12)
                    .glassCard()
                }
            }
            .padding(.top, 8)
        }
    }

    private var replySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !api.isLoggedIn {
                HStack {
                    Image(systemName: "lock.fill")
                        .foregroundStyle(Color.jfTextTertiary)
                    Text(tr("返信するにはログインが必要です"))
                        .font(.subheadline)
                        .foregroundStyle(Color.jfTextTertiary)
                }
                .frame(maxWidth: .infinity)
                .padding(12)
                .glassCard()
            } else {
                Text(tr("返信する"))
                    .font(.headline)
                    .foregroundStyle(Color.jfTextPrimary)

                ForumRulesNote()

                TextEditor(text: $replyText)
                    .frame(minHeight: 80)
                    .scrollContentBackground(.hidden)
                    .background(Color.jfCardBg)
                    .foregroundStyle(Color.jfTextPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                Button {
                    Task { await sendReply() }
                } label: {
                    HStack {
                        if isReplying { ProgressView().tint(.white).scaleEffect(0.7) }
                        Text(isReplying ? tr("送信中...") : tr("返信する"))
                            .font(.subheadline.bold())
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(replyText.isEmpty || isReplying ? Color.gray.opacity(0.4) : Color.jfRed)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .disabled(replyText.isEmpty || isReplying)

                if let result = replyResult {
                    Text(result)
                        .font(.caption)
                        .foregroundStyle(.green)
                }
            }
        }
        .padding(.top, 8)
    }

    private func loadReplies() async {
        isLoadingReplies = true
        guard let url = URL(string: "\(api.baseURL)/api/v1/forum/threads/\(thread.id)/replies") else {
            isLoadingReplies = false
            return
        }
        var req = URLRequest(url: url)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let t = api.authToken { req.setValue("Bearer \(t)", forHTTPHeaderField: "Authorization") }
        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            let decoded = try JSONDecoder().decode(ForumRepliesResponse.self, from: data)
            replies = decoded.replies
        } catch {
            replies = []
        }
        isLoadingReplies = false
    }

    private func sendReply() async {
        isReplying = true
        guard let url = URL(string: "\(api.baseURL)/api/v1/forum/threads/\(thread.id)/replies") else {
            isReplying = false
            return
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let t = api.authToken { req.setValue("Bearer \(t)", forHTTPHeaderField: "Authorization") }
        let payload = ["body": replyText]
        req.httpBody = try? JSONEncoder().encode(payload)
        do {
            let (_, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, 200..<400 ~= http.statusCode {
                replyResult = tr("返信しました！")
                replyText = ""
                await loadReplies()
            } else {
                replyResult = tr("送信に失敗しました")
            }
        } catch {
            replyResult = tr("通信エラー")
        }
        isReplying = false
    }
}

// MARK: - New Thread View

struct NewThreadView: View {
    @EnvironmentObject var api: APIService
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var body_ = ""
    @State private var category = "general"
    @State private var isSubmitting = false

    private let categories = [
        ("general", tr("一般")),
        ("technique", tr("テクニック")),
        ("tournament", tr("大会")),
        ("dojo", tr("道場")),
        ("gear", tr("道具"))
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                categorySection
                titleSection
                bodySection
                ForumRulesNote()
                    .frame(maxWidth: .infinity, alignment: .leading)
                submitButton
            }
            .padding(16)
        }
        .background(Color.jfDarkBg)
        .navigationTitle(tr("新しいトピック"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(tr("キャンセル")) { dismiss() }
                    .foregroundStyle(Color.jfTextSecondary)
            }
        }
    }

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tr("カテゴリ"))
                .font(.headline)
                .foregroundStyle(Color.jfTextPrimary)

            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 8) {
                ForEach(categories, id: \.0) { cat in
                    Button {
                        category = cat.0
                    } label: {
                        Text(cat.1)
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(category == cat.0 ? Color.jfRed : Color.jfCardBg)
                            .foregroundStyle(category == cat.0 ? .white : Color.jfTextSecondary)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
        }
        .padding(16)
        .glassCard()
    }

    private var titleSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tr("タイトル"))
                .font(.headline)
                .foregroundStyle(Color.jfTextPrimary)

            TextField(tr("トピックのタイトル"), text: $title)
                .textInputAutocapitalization(.never)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(Color.jfCardBg)
                .foregroundStyle(Color.jfTextPrimary)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .padding(16)
        .glassCard()
    }

    private var bodySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tr("本文"))
                .font(.headline)
                .foregroundStyle(Color.jfTextPrimary)

            TextEditor(text: $body_)
                .frame(minHeight: 150)
                .scrollContentBackground(.hidden)
                .background(Color.jfCardBg)
                .foregroundStyle(Color.jfTextPrimary)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .padding(16)
        .glassCard()
    }

    private var submitButton: some View {
        let canSubmit = !title.isEmpty && !body_.isEmpty && !isSubmitting
        return Button {
            Task {
                isSubmitting = true
                let success = await api.createForumThread(title: title, body: body_, category: category)
                isSubmitting = false
                if success { dismiss() }
            }
        } label: {
            HStack {
                if isSubmitting { ProgressView().tint(.white) }
                Text(isSubmitting ? tr("投稿中...") : tr("投稿する"))
                    .font(.headline)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(canSubmit ? Color.jfRed : Color.gray.opacity(0.4))
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .disabled(!canSubmit)
    }
}
