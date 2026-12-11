import SwiftUI

struct ContentView: View {
    @EnvironmentObject var api: APIService
    @EnvironmentObject var lang: LanguageManager
    @State private var selectedTab = 0
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @State private var showOnboarding = false

    init() {
        let tabBarAppearance = UITabBarAppearance()
        tabBarAppearance.configureWithOpaqueBackground()
        tabBarAppearance.backgroundColor = UIColor(red: 0.04, green: 0.04, blue: 0.04, alpha: 1.0)
        tabBarAppearance.shadowColor = .clear
        UITabBar.appearance().standardAppearance = tabBarAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabBarAppearance
        UITabBar.appearance().unselectedItemTintColor = UIColor.white.withAlphaComponent(0.35)

        let navBarAppearance = UINavigationBarAppearance()
        navBarAppearance.configureWithOpaqueBackground()
        navBarAppearance.backgroundColor = UIColor.black
        navBarAppearance.titleTextAttributes = [.foregroundColor: UIColor.white]
        navBarAppearance.largeTitleTextAttributes = [.foregroundColor: UIColor.white]
        navBarAppearance.shadowColor = .clear
        UINavigationBar.appearance().standardAppearance = navBarAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navBarAppearance
        UINavigationBar.appearance().compactAppearance = navBarAppearance
    }

    @State private var showQuickLog = false

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                HomeDashboardTab()
                    .fabClearance { showQuickLog = true }
                    .tabItem {
                        Label(lang.t("ホーム", en: "Home", pt: "Início"), systemImage: "house.fill")
                    }
                    .tag(0)

                LearnTab()
                    .fabClearance { showQuickLog = true }
                    .tabItem {
                        Label(lang.t("学ぶ", en: "Learn", pt: "Aprender"), systemImage: "book.fill")
                    }
                    .tag(1)

                VideosTab(showContinueWatching: true)
                    .fabClearance { showQuickLog = true }
                    .tabItem {
                        Label(lang.t("動画", en: "Videos", pt: "Vídeos"), systemImage: "play.rectangle.fill")
                    }
                    .tag(2)

                WearableTab()
                    .fabClearance { showQuickLog = true }
                    .tabItem {
                        Label(lang.t("練習", en: "Train", pt: "Treino"), systemImage: "figure.martial.arts")
                    }
                    .tag(3)

                MyPageTab()
                    .fabClearance { showQuickLog = true }
                    .tabItem {
                        Label(lang.t("マイページ", en: "My Page", pt: "Perfil"), systemImage: "person.circle.fill")
                    }
                    .tag(4)
            }
            .tint(Color.jfRed)

        }
        .sheet(isPresented: $showQuickLog) {
            NavigationStack {
                QuickLogSheet()
            }
        }
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView {
                hasSeenOnboarding = true
                showOnboarding = false
            }
        }
        .onAppear {
            if !hasSeenOnboarding { showOnboarding = true }
        }
    }
}

private extension View {
    /// The floating "+" sits bottom-trailing just above the tab bar (inside each tab, so the
    /// tab bar's own safe area places it). It used to float over the centre of the tab bar,
    /// covering the 動画 tab. Reserve space so the last card can scroll clear of it.
    func fabClearance(action: @escaping () -> Void) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: 72) }
            .overlay(alignment: .bottomTrailing) {
                QuickLogFab(action: action)
                    .padding(.trailing, 18)
                    .padding(.bottom, 12)
            }
    }
}

private struct QuickLogFab: View {
    let action: () -> Void
    @EnvironmentObject var lang: LanguageManager

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [Color.jfRed, Color.jfRed.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 56, height: 56)
                    .shadow(color: Color.jfRed.opacity(0.4), radius: 8, y: 2)
                Image(systemName: "plus")
                    .font(.title2.bold())
                    .foregroundStyle(.white)
            }
        }
        .hapticButtons(.medium)
        .accessibilityIdentifier("quickLogFab")
        .accessibilityLabel(lang.t("記録する", en: "Log"))
    }
}
