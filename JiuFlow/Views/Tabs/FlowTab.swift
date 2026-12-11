import SwiftUI

// MARK: - Game Plan Definitions (maps system names to flow node IDs)

struct GamePlanRoute: Identifiable {
    let id: String
    let name: String
    let icon: String
    let color: Color
    let description: String
    let nodeIds: [String] // ordered path through the flow
}

let gamePlanRoutes: [GamePlanRoute] = [
    // Systems
    GamePlanRoute(
        id: "ryozo",
        name: tr("JiuFlowメソッド"),
        icon: "brain.head.profile",
        color: .purple,
        description: tr("やられない→コントロール→アタック。最短で勝てる王道システム。"),
        nodeIds: ["start", "d_stance", "a_pull", "d_pull_type", "a_seated_guard",
                  "d_guard", "p_closed", "d_cg_opp", "d_cg_sub", "d_cg_sweep"]
    ),
    GamePlanRoute(
        id: "takedown",
        name: tr("テイクダウン重視"),
        icon: "arrow.down.circle",
        color: .green,
        description: tr("立ちで勝負→TD→パス→サイド→マウント→極め。"),
        nodeIds: ["start", "d_stance", "d_td_type", "a_double", "d_td_result",
                  "d_pass_type", "t_side", "d_side_attack", "t_mount", "d_mount_attack"]
    ),
    GamePlanRoute(
        id: "leglock",
        name: tr("足関節ハンター"),
        icon: "figure.walk",
        color: .red,
        description: tr("イマナリ/SLX→サドル→ヒールフック。ダナハーシステム。"),
        nodeIds: ["start", "d_stance", "d_td_type", "a_ll_imanari", "p_saddle",
                  "d_ll", "p_5050", "d_ll_50"]
    ),
    GamePlanRoute(
        id: "butterfly",
        name: tr("バタフライスイーパー"),
        icon: "leaf.fill",
        color: .teal,
        description: tr("バタフライ→アームドラッグ→スイープ→トップ。マルセロ流。"),
        nodeIds: ["start", "d_stance", "a_pull", "d_pull_type", "a_bf_pull",
                  "p_butterfly", "d_bf_arm"]
    ),
    // Pro models
    GamePlanRoute(
        id: "gordon",
        name: tr("トップ制圧システム"),
        icon: "crown.fill",
        color: .yellow,
        description: tr("ボディロック→パス→マウント→RNC。システマティック・トップ。"),
        nodeIds: ["start", "d_stance", "d_td_type", "a_double", "d_td_result",
                  "d_pass_type", "t_side", "d_side_attack", "t_mount", "d_mount_attack", "t_back"]
    ),
    GamePlanRoute(
        id: "marcelo",
        name: tr("バタフライ→バック"),
        icon: "leaf.fill",
        color: .teal,
        description: tr("バタフライ→アームドラッグ→バックテイク→RNC。"),
        nodeIds: ["start", "d_stance", "a_pull", "d_pull_type", "a_bf_pull",
                  "p_butterfly", "d_bf_arm", "t_back"]
    ),
    GamePlanRoute(
        id: "roger",
        name: tr("クラシック王道"),
        icon: "shield.fill",
        color: .brown,
        description: tr("クローズドガード→クロスチョーク→マウント。基本の極み。"),
        nodeIds: ["start", "d_stance", "a_pull", "d_pull_type", "a_seated_guard",
                  "d_guard", "p_closed", "d_cg_opp", "d_cg_sweep", "t_mount", "d_mount_attack"]
    ),
    GamePlanRoute(
        id: "mikey",
        name: tr("50/50フットロック"),
        icon: "circle.hexagongrid",
        color: .pink,
        description: tr("50/50→ヒールフック。足関節革命。"),
        nodeIds: ["start", "d_stance", "a_pull", "d_pull_type", "a_seated_guard",
                  "d_guard", "p_5050", "d_ll_50"]
    ),
    GamePlanRoute(
        id: "craig",
        name: tr("サドル→ヒール"),
        icon: "bolt.fill",
        color: .orange,
        description: tr("Zガード→SLX→サドル→インサイドヒール。"),
        nodeIds: ["start", "d_stance", "a_pull", "d_pull_type", "a_seated_guard",
                  "d_guard", "p_half", "p_saddle", "d_ll"]
    ),
    GamePlanRoute(
        id: "bernardo",
        name: tr("ディープハーフ→スイープ"),
        icon: "arrow.up.circle.fill",
        color: .purple,
        description: tr("ディープハーフ→スイープ→プレッシャーパス。"),
        nodeIds: ["start", "d_stance", "a_pull", "d_pull_type", "a_seated_guard",
                  "d_guard", "p_half", "d_pass_type", "t_side"]
    ),
]

// MARK: - Flow Tab (Main Tab)

struct FlowTab: View {
    @EnvironmentObject var api: APIService
    @EnvironmentObject var premium: PremiumManager
    @State private var selectedPlan: GamePlanRoute?
    @State private var showPlanPicker = false
    @State private var currentNodeId: String = "start"
    @State private var breadcrumb: [String] = []
    @State private var viewMode: Int = 0  // 0=step, 1=overview

    private var currentNode: FlowNode? {
        api.flowNodes.first { $0.id == currentNodeId }
    }

    private var outEdges: [FlowEdge] {
        api.flowEdges.filter { $0.source_id == currentNodeId }
    }

    private var planNodeSet: Set<String> {
        Set(selectedPlan?.nodeIds ?? [])
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // View mode picker
                Picker(tr("表示"), selection: $viewMode) {
                    Text(tr("ステップ")).tag(0)
                    Text(tr("全体図")).tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 6)

                // Game plan selector — always visible above content
                planSelectorBar

                // Content — both use same flow_nodes/flow_edges DB
                if viewMode == 0 {
                    flowContent
                } else {
                    TechniqueVisualGraphView(activePlan: selectedPlan)
                        .environmentObject(api)
                }
            }
            .background(Color.jfDarkBg)
            .navigationTitle(tr("フロー"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { FeedbackButton(page: "フロー") }
            }
            .sheet(isPresented: $showPlanPicker) {
                planPickerSheet
            }
            .task {
                if api.flowNeedsLoad { await api.loadTechniqueFlow() }
                if api.videos.isEmpty { await api.loadVideos() }
            }
        }
    }

    // MARK: - Flow Content

    private var flowContent: some View {
        Group {
            if api.isLoading && api.flowNodes.isEmpty {
                LoadingWithTips()
            } else {
                flowScrollContent
            }
        }
    }

    private var flowScrollContent: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 0) {
                if let plan = selectedPlan {
                    activePlanBanner(plan)
                }

                if !breadcrumb.isEmpty {
                    breadcrumbBar
                }

                if let node = currentNode {
                    currentNodeHero(node)
                }

                if !outEdges.isEmpty {
                    pathsSection
                } else if currentNode != nil {
                    deadEndView
                }
            }
            .padding(.bottom, 40)
        }
    }

    // MARK: - Map Content (Technique Tree)

    // MARK: - Plan Selector Bar

    private var planSelectorBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: "map.fill")
                    .font(.caption2)
                    .foregroundStyle(Color.jfTextTertiary)
                Text(tr("ゲームプラン"))
                    .font(.caption2.bold())
                    .foregroundStyle(Color.jfTextTertiary)
                Spacer()
                if selectedPlan != nil {
                    Text(tr("マップ上でルートがハイライトされます"))
                        .font(.system(size: 9))
                        .foregroundStyle(Color.jfTextTertiary.opacity(0.6))
                }
            }
            .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // "Free" mode
                Button {
                    withAnimation { selectedPlan = nil }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.triangle.branch")
                            .font(.caption2)
                        Text(tr("全体"))
                            .font(.caption.bold())
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(selectedPlan == nil ? Color.jfRed : Color.jfCardBg)
                    .foregroundStyle(selectedPlan == nil ? .white : Color.jfTextSecondary)
                    .clipShape(Capsule())
                }

                ForEach(gamePlanRoutes) { plan in
                    Button {
                        withAnimation {
                            selectedPlan = plan
                            currentNodeId = plan.nodeIds.first ?? "start"
                            breadcrumb = []
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: plan.icon)
                                .font(.caption2)
                            Text(plan.name)
                                .font(.caption.bold())
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(selectedPlan?.id == plan.id ? plan.color : Color.jfCardBg)
                        .foregroundStyle(selectedPlan?.id == plan.id ? .white : Color.jfTextSecondary)
                        .clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
        }
        .padding(.bottom, 4)
        .background(Color.jfDarkBg)
    }

    // MARK: - Active Plan Banner

    private func activePlanBanner(_ plan: GamePlanRoute) -> some View {
        HStack(spacing: 10) {
            Image(systemName: plan.icon)
                .font(.body)
                .foregroundStyle(plan.color)

            VStack(alignment: .leading, spacing: 2) {
                Text(plan.name)
                    .font(.caption.bold())
                    .foregroundStyle(Color.jfTextPrimary)
                Text(plan.description)
                    .font(.caption2)
                    .foregroundStyle(Color.jfTextTertiary)
                    .lineLimit(1)
            }

            Spacer()

            // Progress indicator
            let currentIdx = plan.nodeIds.firstIndex(of: currentNodeId) ?? 0
            Text("\(currentIdx + 1)/\(plan.nodeIds.count)")
                .font(.caption2.bold().monospacedDigit())
                .foregroundStyle(plan.color)
        }
        .padding(10)
        .background(plan.color.opacity(0.08))
        .overlay(
            Rectangle()
                .fill(plan.color)
                .frame(height: 2),
            alignment: .bottom
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
    }

    // MARK: - Breadcrumb

    private var breadcrumbBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                Button {
                    navigateTo(selectedPlan?.nodeIds.first ?? "start")
                    breadcrumb = []
                } label: {
                    Image(systemName: "house.fill")
                        .font(.caption2)
                        .foregroundStyle(Color.jfTextTertiary)
                }

                ForEach(Array(breadcrumb.enumerated()), id: \.offset) { index, nodeId in
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8))
                        .foregroundStyle(Color.jfTextTertiary.opacity(0.4))

                    if let node = api.flowNodes.first(where: { $0.id == nodeId }) {
                        Button {
                            navigateTo(nodeId)
                            breadcrumb = Array(breadcrumb.prefix(index))
                        } label: {
                            Text(node.label ?? node.id)
                                .font(.caption2)
                                .foregroundStyle(Color.jfTextTertiary)
                                .lineLimit(1)
                        }
                    }
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 8))
                    .foregroundStyle(Color.jfTextTertiary.opacity(0.4))

                if let node = currentNode {
                    Text(node.label ?? node.id)
                        .font(.caption2.bold())
                        .foregroundStyle(Color.jfRed)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }

    // MARK: - Current Node Hero

    @State private var showTips = false

    private func currentNodeHero(_ node: FlowNode) -> some View {
        let isOnPlan = planNodeSet.contains(node.id)
        let planColor = selectedPlan?.color ?? Color.jfRed

        return VStack(spacing: 10) {
            // Type icon (compact)
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill((isOnPlan ? planColor : nodeColor(node.node_type)).opacity(0.15))
                        .frame(width: 56, height: 56)
                    Circle()
                        .stroke(isOnPlan ? planColor : nodeColor(node.node_type), lineWidth: 2)
                        .frame(width: 56, height: 56)
                    PositionIcon(nodeId: node.id, nodeType: node.node_type, size: 34)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(node.label ?? node.id)
                        .font(.title3.bold())
                        .foregroundStyle(Color.jfTextPrimary)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        CategoryBadge(text: nodeTypeLabel(node.node_type), color: nodeColor(node.node_type))

                        // Plan step indicator (inline)
                        if isOnPlan, let plan = selectedPlan,
                           let idx = plan.nodeIds.firstIndex(of: node.id) {
                            HStack(spacing: 3) {
                                ForEach(0..<plan.nodeIds.count, id: \.self) { i in
                                    Circle()
                                        .fill(i <= idx ? planColor : Color.jfBorder)
                                        .frame(width: 5, height: 5)
                                }
                            }
                        }
                    }
                }

                Spacer()
            }

            // Description (2 lines max)
            if let desc = node.description, !desc.isEmpty {
                Text(desc)
                    .font(.subheadline)
                    .foregroundStyle(Color.jfTextSecondary)
                    .lineSpacing(3)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Tips (collapsible, hidden by default)
            if let tips = node.tips, !tips.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Button {
                        withAnimation(.spring(response: 0.3)) { showTips.toggle() }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "lightbulb.fill")
                                .font(.caption)
                                .foregroundStyle(.yellow)
                            Text(tr("ヒント"))
                                .font(.caption.bold())
                                .foregroundStyle(.yellow)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(.yellow.opacity(0.6))
                                .rotationEffect(.degrees(showTips ? 90 : 0))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                    }

                    if showTips {
                        Text(tips)
                            .font(.caption)
                            .foregroundStyle(Color.jfTextSecondary)
                            .lineSpacing(4)
                            .padding(.horizontal, 12)
                            .padding(.bottom, 10)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.yellow.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.yellow.opacity(0.15), lineWidth: 1)
                )
            }

            // Video link (in-app) — match by ID, video_url, or title
            let linkedVideo = findVideo(node.video_url, title: node.matchVideoTitle)
            if let video = linkedVideo {
                NavigationLink {
                    VideoDetailView(video: video, baseURL: api.baseURL)
                } label: {
                    videoLinkRow(title: video.displayTitle, subtitle: tr("教則動画"))
                }
            }

            // Matched videos from library
            let matched = matchingVideos(for: node)
            if !matched.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(tr("関連動画"))
                        .font(.caption.bold())
                        .foregroundStyle(Color.jfTextTertiary)
                    ForEach(matched) { video in
                        NavigationLink {
                            VideoDetailView(video: video, baseURL: api.baseURL)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "play.circle.fill")
                                    .foregroundStyle(Color.jfRed)
                                Text(video.displayTitle)
                                    .font(.caption)
                                    .foregroundStyle(Color.jfTextPrimary)
                                    .lineLimit(1)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(Color.jfTextTertiary)
                            }
                        }
                    }
                }
                .padding(10)
                .glassCard(cornerRadius: 12)
            }
        }
        .padding(14)
        .glassCard()
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .id(node.id)
    }

    private func videoLinkRow(title: String, subtitle: String) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.jfRed.opacity(0.12))
                    .frame(width: 40, height: 40)
                Image(systemName: "play.fill")
                    .foregroundStyle(Color.jfRed)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption.bold())
                    .foregroundStyle(Color.jfTextPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(Color.jfTextTertiary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(Color.jfTextTertiary)
        }
        .padding(10)
        .glassCard(cornerRadius: 14)
    }

    // MARK: - Paths Section

    private var pathsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.triangle.branch")
                    .font(.subheadline)
                    .foregroundStyle(Color.jfRed)
                Text(tr("次の展開"))
                    .font(.headline)
                    .foregroundStyle(Color.jfTextPrimary)
                Spacer()
                Text(trf("%ld通り", outEdges.count))
                    .font(.caption.bold())
                    .foregroundStyle(Color.jfTextTertiary)
            }
            .padding(.horizontal, 16)
            .padding(.top, 20)

            // If plan is active, show recommended path first
            let sortedEdges = sortEdgesForPlan(outEdges)

            ForEach(sortedEdges) { edge in
                if let targetId = edge.target_id,
                   let target = api.flowNodes.first(where: { $0.id == targetId }) {
                    pathButton(edge: edge, target: target)
                }
            }
        }
    }

    private func sortEdgesForPlan(_ edges: [FlowEdge]) -> [FlowEdge] {
        guard selectedPlan != nil else { return edges }
        return edges.sorted { a, b in
            let aOnPlan = planNodeSet.contains(a.target_id ?? "")
            let bOnPlan = planNodeSet.contains(b.target_id ?? "")
            if aOnPlan != bOnPlan { return aOnPlan }
            return false
        }
    }

    private func pathButton(edge: FlowEdge, target: FlowNode) -> some View {
        let isOnPlan = planNodeSet.contains(target.id)
        let planColor = selectedPlan?.color ?? Color.jfRed

        return Button {
            breadcrumb.append(currentNodeId)
            navigateTo(target.id)
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill((isOnPlan ? planColor : nodeColor(target.node_type)).opacity(0.15))
                        .frame(width: 44, height: 44)
                    PositionIcon(nodeId: target.id, nodeType: target.node_type, size: 32)
                }

                VStack(alignment: .leading, spacing: 3) {
                    if let edgeLabel = edge.label, !edgeLabel.isEmpty {
                        Text(edgeLabel)
                            .font(.caption)
                            .foregroundStyle(edgeLabelColor(edge.category))
                    }

                    Text(target.label ?? target.id)
                        .font(.subheadline.bold())
                        .foregroundStyle(Color.jfTextPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 8) {
                        Text(nodeTypeLabel(target.node_type))
                            .font(.caption2)
                            .foregroundStyle(nodeColor(target.node_type))

                        if isOnPlan {
                            HStack(spacing: 3) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.caption2)
                                Text(selectedPlan?.name ?? "")
                                    .font(.caption2)
                            }
                            .foregroundStyle(planColor)
                        }

                        if target.video_url != nil || target.description != nil {
                            Image(systemName: "doc.text.fill")
                                .font(.caption2)
                                .foregroundStyle(Color.jfTextTertiary)
                        }
                    }
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .foregroundStyle(isOnPlan ? planColor : Color.jfTextTertiary)
            }
            .padding(12)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isOnPlan ? planColor.opacity(0.3) : Color.clear, lineWidth: 1.5)
            )
            .glassCard(cornerRadius: 14)
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Dead End

    private var deadEndView: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 44))
                .foregroundStyle(.green)
            Text(tr("ここが終点です"))
                .font(.headline)
                .foregroundStyle(Color.jfTextPrimary)

            Button {
                navigateTo(selectedPlan?.nodeIds.first ?? "start")
                breadcrumb = []
            } label: {
                Label(tr("最初からやり直す"), systemImage: "arrow.counterclockwise")
                    .font(.subheadline.bold())
                    .foregroundStyle(Color.jfRed)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.jfRed.opacity(0.3), lineWidth: 1)
                    )
            }
            .padding(.horizontal, 16)
        }
        .padding(.top, 32)
    }

    // MARK: - Plan Picker Sheet

    private var planPickerSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    // Free mode
                    Button {
                        selectedPlan = nil
                        currentNodeId = "start"
                        breadcrumb = []
                        showPlanPicker = false
                    } label: {
                        HStack(spacing: 14) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(Color.gray.opacity(0.12))
                                    .frame(width: 52, height: 52)
                                Image(systemName: "arrow.triangle.branch")
                                    .font(.title3)
                                    .foregroundStyle(.gray)
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(tr("自由探索"))
                                    .font(.subheadline.bold())
                                    .foregroundStyle(Color.jfTextPrimary)
                                Text(tr("全てのノードを自由に探索"))
                                    .font(.caption)
                                    .foregroundStyle(Color.jfTextTertiary)
                            }
                            Spacer()
                            if selectedPlan == nil {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(Color.jfRed)
                            }
                        }
                        .padding(14)
                        .glassCard()
                    }

                    ForEach(gamePlanRoutes) { plan in
                        Button {
                            selectedPlan = plan
                            currentNodeId = plan.nodeIds.first ?? "start"
                            breadcrumb = []
                            showPlanPicker = false
                        } label: {
                            HStack(spacing: 14) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 14)
                                        .fill(plan.color.opacity(0.12))
                                        .frame(width: 52, height: 52)
                                    Image(systemName: plan.icon)
                                        .font(.title3)
                                        .foregroundStyle(plan.color)
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(plan.name)
                                        .font(.subheadline.bold())
                                        .foregroundStyle(Color.jfTextPrimary)
                                    Text(plan.description)
                                        .font(.caption)
                                        .foregroundStyle(Color.jfTextTertiary)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                    Text(trf("%ldステップ", plan.nodeIds.count))
                                        .font(.caption2)
                                        .foregroundStyle(plan.color)
                                }
                                Spacer()
                                if selectedPlan?.id == plan.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(plan.color)
                                }
                            }
                            .padding(14)
                            .glassCard()
                        }
                    }
                }
                .padding(16)
            }
            .background(Color.jfDarkBg)
            .navigationTitle(tr("ゲームプラン"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("閉じる")) { showPlanPicker = false }
                        .foregroundStyle(Color.jfTextSecondary)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: - Navigation

    private func navigateTo(_ nodeId: String) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
            currentNodeId = nodeId
        }
    }

    // MARK: - Video Matching

    /// Find a video by ID, URL, or title match
    private func findVideo(_ ref: String?, title: String?) -> Video? {
        if let ref = ref, !ref.isEmpty {
            if let v = api.videos.first(where: { $0.id == ref }) { return v }
            if let v = api.videos.first(where: { $0.video_url == ref }) { return v }
        }
        if let t = title, !t.isEmpty {
            if let v = api.videos.first(where: { $0.title == t }) { return v }
            if let v = api.videos.first(where: {
                ($0.title ?? "").localizedCaseInsensitiveContains(t) ||
                t.localizedCaseInsensitiveContains($0.title ?? "???")
            }) { return v }
        }
        return nil
    }

    private func matchingVideos(for node: FlowNode) -> [Video] {
        guard let label = node.matchLabel, !label.isEmpty else { return [] }
        return api.videos.filter { video in
            guard let title = video.title else { return false }
            return title.localizedCaseInsensitiveContains(label) ||
                   label.localizedCaseInsensitiveContains(title)
        }
    }

    // MARK: - Helpers

    private func nodeColor(_ type: String?) -> Color {
        switch type {
        case "start": return .green; case "decision": return .yellow; case "action": return .blue
        case "position": return .purple; case "submission": return .red; case "result": return .cyan
        case "top": return .orange; default: return .gray
        }
    }

    private func nodeEmoji(_ type: String?) -> String {
        switch type {
        case "start": return "🏁"; case "decision": return "🤔"; case "action": return "⚡"
        case "position": return "🤼"; case "submission": return "🔒"; case "result": return "✅"
        case "top": return "👆"; default: return "●"
        }
    }

    private func nodeTypeLabel(_ type: String?) -> String {
        switch type {
        case "start": return tr("スタート"); case "decision": return tr("判断"); case "action": return tr("アクション")
        case "position": return tr("ポジション"); case "submission": return tr("極め"); case "result": return tr("結果")
        case "top": return tr("トップ"); default: return type ?? ""
        }
    }

    private func edgeLabelColor(_ category: String?) -> Color {
        switch category {
        case "yes": return .green; case "no": return .orange; case "counter": return .yellow
        case "transition": return .blue; case "td": return .cyan; default: return Color.jfTextSecondary
        }
    }
}

// FlowTabWithPlan moved to FlowTabWithPlan.swift
