import SwiftUI

struct VideosTab: View {
    @EnvironmentObject var api: APIService
    @EnvironmentObject var premium: PremiumManager
    @EnvironmentObject var watchHistory: WatchHistoryStore
    /// Show the "続きから見る" row. Used by the root 動画 tab; off inside LearnTab.
    var showContinueWatching: Bool = false
    @State private var searchText = ""
    @State private var selectedType: String?
    @State private var hasLoaded = false
    @State private var sortOrder: VideoSortOrder = .newest

    /// Sort orders available above the video list.
    enum VideoSortOrder: String, CaseIterable {
        case newest, popular, oldest
        var label: String {
            switch self {
            case .newest: return tr("新着順")
            case .popular: return tr("人気順")
            case .oldest: return tr("古い順")
            }
        }
    }

    /// Only show tutorial videos for now
    private var tutorialVideos: [Video] {
        api.videos.filter { $0.video_type == "tutorial" }
    }

    /// New videos from the last 14 days, newest first. Shown as its own row
    /// so fresh class recordings are one tap away without scrolling the archive.
    private var newArrivalVideos: [Video] {
        guard searchText.isEmpty, selectedType == nil else { return [] }
        let cutoff = Date().addingTimeInterval(-14 * 24 * 3600)
        return newestFirstCatalog.filter { ($0.createdDate ?? .distantPast) >= cutoff }
    }

    /// Tutorial catalog sorted newest-first with precomputed dates. This is the
    /// canonical order for the free tier: the first `premium.videoLimit` items
    /// stay free regardless of the user's current sort/filter, so sorting can
    /// never unlock a paid video or lock a free one.
    private var newestFirstCatalog: [Video] {
        tutorialVideos
            .map { ($0.createdDate ?? .distantPast, $0) }
            .sorted { $0.0 > $1.0 }
            .map { $0.1 }
    }

    /// IDs of the videos that are watchable without a subscription.
    private var freeVideoIds: Set<String> {
        Set(newestFirstCatalog.prefix(premium.videoLimit).map { $0.id })
    }

    /// Whether a video is watchable by the current user without a subscription.
    private func isFreeAccessible(_ video: Video) -> Bool {
        premium.isPremium || freeVideoIds.contains(video.id)
    }

    private var filteredVideos: [Video] {
        var result = tutorialVideos
        if let type = selectedType {
            result = result.filter { VideoCategory.matches(video: $0, category: type) }
        }
        if !searchText.isEmpty {
            let q = searchText.lowercased()
            result = result.filter {
                ($0.title ?? "").lowercased().contains(q)
                    || ($0.title_en ?? "").lowercased().contains(q)
                    || ($0.title_pt ?? "").lowercased().contains(q)
                    || ($0.description ?? "").lowercased().contains(q)
                    || ($0.description_en ?? "").lowercased().contains(q)
                    || ($0.description_pt ?? "").lowercased().contains(q)
                    || ($0.author_name ?? "").lowercased().contains(q)
            }
        }
        // Precompute sort keys once (parsing dates inside the comparator is O(n log n) parses).
        switch sortOrder {
        case .newest:
            result = result.map { ($0.createdDate ?? .distantPast, $0) }
                .sorted { $0.0 > $1.0 }.map { $0.1 }
        case .oldest:
            result = result.map { ($0.createdDate ?? .distantPast, $0) }
                .sorted { $0.0 < $1.0 }.map { $0.1 }
        case .popular:
            result = result.map { ($0.view_count ?? 0, $0) }
                .sorted { $0.0 > $1.0 }.map { $0.1 }
        }
        return result
    }

    private var recentVideos: [Video] {
        guard showContinueWatching, searchText.isEmpty, selectedType == nil else { return [] }
        let byId = Dictionary(uniqueKeysWithValues: api.videos.map { ($0.id, $0) })
        return watchHistory.recentVideoIds(limit: 10).compactMap { byId[$0] }
    }

    var body: some View {
        NavigationStack {
            Group {
                if api.isLoading && api.videos.isEmpty {
                    VStack(spacing: 14) {
                        ForEach(0..<4, id: \.self) { _ in
                            SkeletonCard(height: 200)
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                } else if filteredVideos.isEmpty {
                    EmptyStateView(
                        icon: "play.slash",
                        title: tr("動画が見つかりません"),
                        message: searchText.isEmpty ? tr("引っ張って再読み込みしてください") : tr("検索条件を変更してください")
                    )
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 16, pinnedViews: [.sectionHeaders]) {
                            if !recentVideos.isEmpty {
                                continueWatchingSection
                            }

                            if !newArrivalVideos.isEmpty {
                                newArrivalsSection
                            }

                            Section {
                                ForEach(filteredVideos, id: \.id) { video in
                                    if isFreeAccessible(video) {
                                        NavigationLink {
                                            VideoDetailView(video: video, baseURL: api.baseURL)
                                        } label: {
                                            VideoFeedCard(video: video, baseURL: api.baseURL)
                                        }
                                    } else {
                                        NavigationLink {
                                            SubscriptionView()
                                        } label: {
                                            ZStack {
                                                VideoFeedCard(video: video, baseURL: api.baseURL)
                                                    .blur(radius: 3)
                                                LockedVideoOverlay()
                                            }
                                            .clipShape(RoundedRectangle(cornerRadius: 12))
                                        }
                                    }
                                }
                            } header: {
                                VStack(spacing: 6) {
                                    categoryFilterRow
                                    sortOrderRow
                                }
                                .padding(.vertical, 6)
                                .background(Color.jfDarkBg)
                            }
                        }
                        .padding(.bottom, 20)
                    }
                }
            }
            .navigationTitle(tr("動画"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { FeedbackButton(page: "動画") }
            }
            .searchable(text: $searchText, prompt: tr("動画を検索"))
            .background(Color.jfDarkBg)
            .scrollContentBackground(.hidden)
            .task(id: hasLoaded) {
                guard !hasLoaded else { return }
                if api.videos.isEmpty {
                    await api.loadVideos()
                }
                hasLoaded = true
            }
            .refreshable {
                await api.loadVideos()
            }
        }
    }

    // MARK: - Sort Order Row

    private var sortOrderRow: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.up.arrow.down")
                .font(.caption2)
                .foregroundStyle(Color.jfTextTertiary)
            ForEach(VideoSortOrder.allCases, id: \.self) { order in
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { sortOrder = order }
                } label: {
                    Text(order.label)
                        .font(.caption)
                        .foregroundStyle(sortOrder == order ? Color.jfTextPrimary : Color.jfTextTertiary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(sortOrder == order ? Color.jfRed.opacity(0.2) : Color.clear)
                        .clipShape(Capsule())
                }
                .accessibilityIdentifier("sort_\(order.rawValue)")
            }
            Spacer()
        }
        .padding(.horizontal, 12)
    }

    // MARK: - New Arrivals Section

    private var newArrivalsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(tr("新着"))
                    .font(.subheadline.bold())
                    .foregroundStyle(Color.jfTextPrimary)
                Text(tr("直近2週間"))
                    .font(.caption2)
                    .foregroundStyle(Color.jfTextTertiary)
            }
            .padding(.horizontal, 12)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(newArrivalVideos) { video in
                        if isFreeAccessible(video) {
                            NavigationLink {
                                VideoDetailView(video: video, baseURL: api.baseURL)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    CachedThumbnail(url: video.fullThumbnailURL(baseURL: api.baseURL), width: 160, height: 90)
                                    Text(video.displayTitle)
                                        .font(.caption)
                                        .foregroundStyle(Color.jfTextSecondary)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                        .frame(width: 160, alignment: .leading)
                                }
                            }
                            .accessibilityIdentifier("newArrival_\(video.id)")
                        } else {
                            NavigationLink {
                                SubscriptionView()
                            } label: {
                                ZStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        CachedThumbnail(url: video.fullThumbnailURL(baseURL: api.baseURL), width: 160, height: 90)
                                        Text(video.displayTitle)
                                            .font(.caption)
                                            .foregroundStyle(Color.jfTextSecondary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                            .frame(width: 160, alignment: .leading)
                                    }
                                    .blur(radius: 3)
                                    LockedVideoOverlay()
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            .accessibilityIdentifier("newArrivalLocked_\(video.id)")
                        }
                    }
                }
                .padding(.horizontal, 12)
            }
        }
    }

    // MARK: - Category Filter Row

    private var categoryFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(title: tr("すべて"), isSelected: selectedType == nil) {
                    selectedType = nil
                }
                ForEach(VideoCategory.all, id: \.self) { cat in
                    FilterChip(title: cat.label, isSelected: selectedType == cat.id) {
                        selectedType = (selectedType == cat.id) ? nil : cat.id
                    }
                }
            }
            .padding(.horizontal, 12)
        }
    }

    // MARK: - Continue Watching

    private var continueWatchingSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tr("続きから見る"))
                .font(.subheadline.bold())
                .foregroundStyle(Color.jfTextPrimary)
                .padding(.horizontal, 12)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(recentVideos) { video in
                        NavigationLink {
                            VideoDetailView(video: video, baseURL: api.baseURL)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                CachedThumbnail(url: video.fullThumbnailURL(baseURL: api.baseURL), width: 160, height: 90)
                                Text(video.displayTitle)
                                    .font(.caption)
                                    .foregroundStyle(Color.jfTextSecondary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                    .frame(width: 160, alignment: .leading)
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
            }
        }
    }
}

// MARK: - Video Category (keyword matching, same approach as the web version)

struct VideoCategory: Hashable {
    let id: String
    let label: String
    let keywords: [String]

    static let all: [VideoCategory] = [
        VideoCategory(id: "guard", label: tr("ガード"), keywords: ["guard", "ガード", "closed guard", "open guard", "spider", "lasso", "de la riva", "delariva", "x-guard", "half guard", "ハーフ"]),
        VideoCategory(id: "passing", label: tr("パス"), keywords: ["pass", "パス", "toreando", "knee cut", "膝切", "over under", "torreando"]),
        VideoCategory(id: "back", label: tr("バック"), keywords: ["back", "バック", "rear naked", "rnc", "back take", "バックテイク"]),
        VideoCategory(id: "submissions", label: tr("極め技"), keywords: ["submission", "極め", "choke", "チョーク", "armbar", "アームバー", "triangle", "三角", "kimura", "キムラ", "omoplata", "heel hook", "ヒール", "foot lock", "足関"]),
        VideoCategory(id: "sweeps", label: tr("スイープ"), keywords: ["sweep", "スイープ", "scissor", "シザー", "flower", "pendulum", "hip bump"]),
        VideoCategory(id: "takedowns", label: tr("テイクダウン"), keywords: ["takedown", "テイクダウン", "投げ", "single leg", "double leg", "シングル", "ダブル", "osoto", "大外", "uchi mata", "内股", "seoi", "背負"]),
    ]

    static func matches(video: Video, category id: String) -> Bool {
        guard let cat = all.first(where: { $0.id == id }) else { return true }
        let haystack = [
            video.title, video.title_en, video.title_pt,
            video.description, video.description_en, video.description_pt,
        ]
        .compactMap { $0?.lowercased() }
        .joined(separator: " ")
        return cat.keywords.contains { haystack.contains($0) }
    }
}

// MARK: - Filter Chip

struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption.bold())
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(isSelected ? Color.jfRed : Color.jfCardBg)
                .foregroundStyle(isSelected ? .white : .jfTextSecondary)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(isSelected ? Color.clear : Color.jfBorder, lineWidth: 1)
                )
        }
        .sensoryFeedback(.selection, trigger: isSelected)
    }
}

// MARK: - Cached Thumbnail

struct CachedThumbnail: View {
    let url: URL?
    var width: CGFloat = 140
    var height: CGFloat = 80

    var body: some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image):
                image.resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: width, height: height)
                    .clipped()
            case .failure:
                placeholder
            default:
                ShimmerView()
                    .frame(width: width, height: height)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var placeholder: some View {
        ZStack {
            Color.jfCardBg
            Image(systemName: "play.fill")
                .font(.body)
                .foregroundStyle(Color.jfTextTertiary)
        }
        .frame(width: width, height: height)
    }
}

// MARK: - Video Feed Card (YouTube-style full width)

struct VideoFeedCard: View {
    let video: Video
    let baseURL: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Full-width thumbnail (16:9 aspect) with caching
            ZStack(alignment: .bottomLeading) {
                CachedAsyncImage(url: video.fullThumbnailURL(baseURL: baseURL), aspectRatio: 16/9)
                    .frame(maxWidth: .infinity)
                    .aspectRatio(16/9, contentMode: .fill)
                    .clipped()

                // Overlay badges
                HStack(spacing: 6) {
                    if let type = video.video_type {
                        Text(videoTypeLabel(type))
                            .font(.caption2.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(videoTypeColor(type).opacity(0.85))
                            .clipShape(Capsule())
                    }
                    Spacer()
                    // Play icon
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 36))
                        .foregroundStyle(.white.opacity(0.9))
                        .shadow(color: .black.opacity(0.5), radius: 8)
                }
                .padding(10)
            }

            // Info row
            HStack(alignment: .top, spacing: 10) {
                // Author avatar placeholder
                ZStack {
                    Circle().fill(Color.jfRed.opacity(0.12))
                    Text("🥋").font(.caption)
                }
                .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 3) {
                    Text(video.displayTitle)
                        .font(.subheadline.bold())
                        .foregroundStyle(Color.jfTextPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 6) {
                        if let author = video.author_name {
                            Text(author)
                                .font(.caption)
                                .foregroundStyle(Color.jfTextTertiary)
                        }
                        if let rel = video.relativeDate {
                            Text((L10n.language == "ja" ? "・" : "· ") + rel)
                                .font(.caption)
                                .foregroundStyle(Color.jfTextTertiary)
                        }
                        if let views = video.view_count, views > 0 {
                            Text(trf("・%ld回再生", views))
                                .font(.caption)
                                .foregroundStyle(Color.jfTextTertiary)
                        }
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .background(Color.jfCardBg.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("videoFeedCard")
    }
}

// MARK: - Video List Card (kept for compatibility)

struct VideoListCard: View {
    let video: Video
    let baseURL: String

    var body: some View {
        HStack(spacing: 14) {
            ZStack(alignment: .bottomTrailing) {
                CachedThumbnail(url: video.fullThumbnailURL(baseURL: baseURL), width: 140, height: 80)
                Image(systemName: "play.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.white.opacity(0.9))
                    .shadow(radius: 4)
                    .padding(4)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(video.displayTitle)
                    .font(.subheadline.bold())
                    .foregroundStyle(Color.jfTextPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                HStack(spacing: 8) {
                    if let type = video.video_type {
                        CategoryBadge(text: type, color: videoTypeColor(type))
                    }
                    if let views = video.view_count, views > 0 {
                        Label("\(views)", systemImage: "eye")
                            .font(.caption2)
                            .foregroundStyle(Color.jfTextTertiary)
                    }
                }

                if let author = video.author_name {
                    Text(author)
                        .font(.caption2)
                        .foregroundStyle(Color.jfTextTertiary)
                }
            }
        }
        .padding(10)
        .glassCard(cornerRadius: 14)
    }
}

// MARK: - Video Grid Card

struct VideoGridCard: View {
    let video: Video
    let baseURL: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .center) {
                GeometryReader { geo in
                    CachedThumbnail(url: video.fullThumbnailURL(baseURL: baseURL),
                                   width: geo.size.width, height: 110)
                }
                .frame(height: 110)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                Image(systemName: "play.circle.fill")
                    .font(.largeTitle)
                    .foregroundStyle(.white.opacity(0.85))
                    .shadow(radius: 6)

                // Type badge
                if let type = video.video_type {
                    VStack {
                        HStack {
                            Spacer()
                            Text(videoTypeLabel(type))
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(.black.opacity(0.7))
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                                .foregroundStyle(.white)
                                .padding(6)
                        }
                        Spacer()
                    }
                }
            }

            Text(video.displayTitle)
                .font(.caption.bold())
                .foregroundStyle(Color.jfTextPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            if let views = video.view_count, views > 0 {
                Label(trf("%ld 回", views), systemImage: "eye")
                    .font(.caption2)
                    .foregroundStyle(Color.jfTextTertiary)
            }
        }
        .padding(8)
        .glassCard(cornerRadius: 14)
    }
}

// MARK: - Video Detail View

struct VideoDetailView: View {
    let video: Video
    let baseURL: String
    @EnvironmentObject var lang: LanguageManager
    @EnvironmentObject var watchHistory: WatchHistoryStore
    @EnvironmentObject var favorites: FavoritesStore
    @State private var selectedLang: String = "ja"
    @State private var isPlaying = true
    @State private var masteryLevel: Int = 0
    @State private var showPracticeLog = false
    @State private var fullscreenURL: URL?
    @StateObject private var journal = JournalStore()

    private var dubbed: DubbedVideoService { .shared }

    private var currentVideoURL: String {
        // Prefer the server-provided localized URL (HeyGen-translated, owned by us)
        if let serverURL = video.localizedVideoURL(lang: selectedLang), !serverURL.isEmpty {
            // For JA the server URL is just the source; that's still the right answer.
            return serverURL
        }
        // Fallback to the legacy DubbedVideoService mapping for any langs not yet covered server-side.
        guard let original = video.video_url else { return "" }
        return dubbed.videoURL(for: original, language: selectedLang)
    }

    private var availableLangs: [String] {
        guard let original = video.video_url else { return ["ja"] }
        return dubbed.availableLanguages(for: original)
    }

    private let langLabels: [String: String] = [
        "ja": tr("日本語"), "en": "English", "pt": "Portugues", "es": "Espanol",
        "ko": "한국어", "zh": tr("中文"), "fr": "Francais", "de": "Deutsch",
        "it": "Italiano", "ru": "Русский", "ar": "العربية", "hi": "हिंदी",
        "th": "ไทย", "id": "Indonesia"
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Video player (inline)
                if isPlaying {
                    InlineVideoPlayer(
                        videoURL: currentVideoURL,
                        autoplay: true,
                        onFullscreen: directMediaURL != nil ? { fullscreenURL = directMediaURL } : nil
                    )
                    .transition(.opacity)
                } else {
                    // Thumbnail with play button
                    Button { withAnimation { isPlaying = true } } label: {
                        ZStack {
                            AsyncImage(url: video.fullThumbnailURL(baseURL: baseURL)) { image in
                                image.resizable().scaledToFit()
                            } placeholder: {
                                ShimmerView().aspectRatio(16/9, contentMode: .fit)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 16))

                            // Play overlay
                            ZStack {
                                Circle()
                                    .fill(.black.opacity(0.5))
                                    .frame(width: 72, height: 72)
                                Image(systemName: "play.fill")
                                    .font(.title)
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                }

                // Title & info
                Text(video.displayTitle)
                    .font(.title3.bold())
                    .foregroundStyle(Color.jfTextPrimary)

                HStack(spacing: 12) {
                    if let type = video.video_type {
                        CategoryBadge(text: typeLabel(type), color: videoTypeColor(type))
                    }
                    if let rel = video.relativeDate {
                        Text(rel)
                            .font(.caption)
                            .foregroundStyle(Color.jfTextTertiary)
                    }
                    if let views = video.view_count, views > 0 {
                        Label("\(views)", systemImage: "eye")
                            .font(.caption)
                            .foregroundStyle(Color.jfTextTertiary)
                    }
                }

                // Language switcher
                if availableLangs.count > 1 {
                    langSwitcher
                }

                // Description
                if !video.displayDescription.isEmpty {
                    Text(video.displayDescription)
                        .font(.subheadline)
                        .foregroundStyle(Color.jfTextSecondary)
                        .lineSpacing(4)
                }

                Divider().background(Color.jfBorder)

                // Mastery rating
                MasteryRatingView(
                    techniqueName: video.displayTitle,
                    level: $masteryLevel
                ) {
                    saveMastery()
                }

                // Quick practice log
                Button { showPracticeLog = true } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.body)
                            .foregroundStyle(.green)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("この技を練習した"))
                                .font(.subheadline.bold())
                                .foregroundStyle(Color.jfTextPrimary)
                            Text(tr("練習日記に記録する"))
                                .font(.caption)
                                .foregroundStyle(Color.jfTextTertiary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(Color.jfTextTertiary)
                    }
                    .padding(12)
                    .glassCard(cornerRadius: 14)
                }

                // Review
                ReviewView(targetType: "video", targetId: video.id)
            }
            .padding()
        }
        .background(Color.jfDarkBg)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    favorites.toggle(video.id)
                } label: {
                    Image(systemName: favorites.isFavorite(video.id) ? "heart.fill" : "heart")
                        .foregroundStyle(favorites.isFavorite(video.id) ? Color.jfRed : Color.jfTextSecondary)
                }
                .sensoryFeedback(.selection, trigger: favorites.isFavorite(video.id))
                .accessibilityLabel(tr("お気に入り"))
                .accessibilityIdentifier("favoriteButton")
            }
        }
        .onAppear {
            selectedLang = lang.current
            loadMastery()
            watchHistory.record(videoId: video.id)
        }
        .fullScreenCover(isPresented: Binding(
            get: { fullscreenURL != nil },
            set: { if !$0 { fullscreenURL = nil } }
        )) {
            if let url = fullscreenURL {
                FullscreenVideoPlayer(url: url)
            }
        }
        .sheet(isPresented: $showPracticeLog) {
            NavigationStack {
                JournalEntryEditView(
                    store: journal,
                    entry: JournalEntry(
                        id: UUID().uuidString,
                        date: Date(),
                        duration: 60,
                        type: "drill",
                        notes: "動画で学習: \(video.displayTitle)",
                        techniques: [video.displayTitle],
                        rating: 3
                    ),
                    isNew: true
                )
            }
        }
    }

    // MARK: - Language Switcher

    private var langSwitcher: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(availableLangs, id: \.self) { code in
                    Button {
                        selectedLang = code
                        if isPlaying { isPlaying = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { isPlaying = true } }
                    } label: {
                        Text(langLabels[code] ?? code)
                            .font(.caption2.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(selectedLang == code ? Color.jfRed : Color.jfCardBg)
                            .foregroundStyle(selectedLang == code ? .white : Color.jfTextSecondary)
                            .clipShape(Capsule())
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private func typeLabel(_ type: String) -> String {
        switch type {
        case "tutorial": return tr("教則")
        case "documentary": return tr("ドキュメンタリー")
        case "match": return tr("試合")
        case "short": return tr("ショート")
        default: return type
        }
    }

    private func saveMastery() {
        UserDefaults.standard.set(masteryLevel, forKey: "mastery_\(video.id)")
    }

    private func loadMastery() {
        masteryLevel = UserDefaults.standard.integer(forKey: "mastery_\(video.id)")
    }

    /// Direct media URL (mp4/m3u8) that can be opened in a native fullscreen AVPlayer.
    /// Cloudflare iframe URLs keep using the iframe's own fullscreen instead.
    private var directMediaURL: URL? {
        let raw = currentVideoURL
        guard !raw.contains("cloudflarestream"),
              raw.hasPrefix("http"),
              raw.lowercased().hasSuffix(".mp4") || raw.lowercased().hasSuffix(".m3u8"),
              let url = URL(string: raw)
        else { return nil }
        return url
    }
}

// MARK: - Helpers

func videoTypeColor(_ type: String) -> Color {
    switch type.lowercased() {
    case "tutorial": return .blue
    case "match": return .red
    case "highlight": return .orange
    case "breakdown": return .purple
    case "seminar": return .green
    case "documentary": return .teal
    case "short": return .pink
    default: return .gray
    }
}

func videoTypeLabel(_ type: String) -> String {
    switch type.lowercased() {
    case "tutorial": return tr("教則")
    case "match": return tr("試合")
    case "highlight": return tr("ハイライト")
    case "breakdown": return tr("分析")
    case "seminar": return tr("セミナー")
    case "documentary": return tr("ドキュメンタリー")
    case "short": return tr("ショート")
    default: return type
    }
}
