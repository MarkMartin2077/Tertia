//
//  ContentView.swift
//  Tertia
//
//  Created by Mark Martin on 4/28/26.
//

import SwiftUI

enum AppTab: Hashable {
    case play, stats, settings
}

struct ContentView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var introductoryMode: GameMode?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(GameCenterService.self) private var gameCenter
    @Environment(HighScoreStore.self) private var highScoreStore
    @Environment(DailyStore.self) private var dailyStore
    @State private var selectedTab: AppTab = .play
    @State private var requestedPlayMode: GameMode?
    @State private var requestedInvite: PendingMatchInvite?
    @State private var requestedTutorialSource: TutorialAnalytics.Source?

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Play", systemImage: "gamecontroller.fill", value: AppTab.play) {
                PlayCoordinator(
                    requestedMode: $requestedPlayMode,
                    requestedInvite: $requestedInvite,
                    requestedTutorialSource: $requestedTutorialSource
                )
            }
            Tab("Stats", systemImage: "chart.bar.fill", value: AppTab.stats) {
                StatsView(onPlay: { mode in
                    requestedPlayMode = mode
                    selectedTab = .play
                })
            }
            Tab("Settings", systemImage: "gearshape.fill", value: AppTab.settings) {
                SettingsView(onReplayTutorial: {
                    requestedTutorialSource = .settingsReplay
                    requestedPlayMode = .tutorial
                    selectedTab = .play
                })
            }
        }
        .fullScreenCover(isPresented: showingOnboarding, onDismiss: {
            guard let mode = introductoryMode else { return }
            introductoryMode = nil
            if mode == .tutorial { requestedTutorialSource = .firstRunAutoLaunch }
            selectedTab = .play
            requestedPlayMode = mode
        }) {
            OnboardingView { mode in
                introductoryMode = mode
                hasCompletedOnboarding = true
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { dailyStore.rolloverIfNeeded() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            dailyStore.rolloverIfNeeded()
        }
        .onChange(of: gameCenter.isAuthenticated) { _, newValue in
            guard newValue else { return }
            // Auth completed — push the player's current local Time Attack
            // best to Game Center so existing players don't have to replay
            // to populate the leaderboard.
            Task {
                if let timeAttackBest = highScoreStore.bestScore(forDuration: 300) {
                    await gameCenter.submitTimeAttackScore(timeAttackBest)
                }
            }
        }
        .onChange(of: gameCenter.pendingActivityRequest) { _, request in
            guard let request else { return }
            // Game Center asked us to launch an activity — switch to Play
            // and start the matching mode. Consume the request so it doesn't
            // re-fire on the next view update.
            requestedPlayMode = request.suggestedMode
            selectedTab = .play
            gameCenter.clearPendingActivityRequest()
        }
        .onChange(of: gameCenter.pendingMatchInvite) { _, invite in
            guard let invite else { return }
            // Friend tapped Accept on a Messages invite — surface to the
            // Play tab and let PlayCoordinator open the invite-driven
            // matchmaker. Consume so we don't re-fire on later view updates.
            requestedInvite = invite
            selectedTab = .play
            gameCenter.clearPendingMatchInvite()
        }
    }

    private var showingOnboarding: Binding<Bool> {
        Binding(
            get: { !hasCompletedOnboarding },
            set: { _ in }
        )
    }
}

#Preview {
    ContentView()
        .environment(HighScoreStore())
}
