//
//  SettingsView.swift
//  Tertia
//
//  Created by Mark Martin on 4/28/26.
//

import SwiftUI

enum ColorSchemePreference: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct SettingsView: View {
    @AppStorage("classicCoaching") private var classicCoaching = true
    @AppStorage("automaticDeals") private var automaticDeals = false

    @AppStorage("colorInitials") private var initials = false
    @AppStorage("contrastInk") private var contrastInk = false
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate
    @AppStorage("colorSchemePreference") private var colorSchemePreference: ColorSchemePreference = .system
    @AppStorage("soundEnabled") private var soundEnabled: Bool = true
    @AppStorage("hapticsEnabled") private var hapticsEnabled: Bool = true
    @AppStorage("musicEnabled") private var musicEnabled: Bool = true
    @Environment(GameCenterService.self) private var gameCenter
    @Environment(MusicService.self) private var music

    /// Settings can request a tutorial replay by writing through these
    /// bindings — they share the same channel the daily-launch flow uses.
    var onReplayTutorial: (() -> Void)? = nil

    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker("Theme", selection: $colorSchemePreference) {
                        ForEach(ColorSchemePreference.allCases) { preference in
                            Text(preference.label).tag(preference)
                        }
                    }
                    BoardPicker()
                }

                Section {
                    Toggle("High-contrast symbols", isOn: $contrastInk)
                    if differentiate {
                        Label("Color labels enabled by iOS", systemImage: "checkmark.circle.fill")
                    } else {
                        Toggle("Show color labels", isOn: $initials)
                    }
                    HStack {
                        ForEach(CardColor.allCases, id: \.self) { color in
                            ExampleCard(card: SetCard(shape: .circle, count: .one, color: color, fill: .filled))
                        }
                    }
                    .frame(maxHeight: 90)
                } header: {
                    Text("Card visibility")
                } footer: {
                    Text("R, G and B identify red, green and blue. Labels also appear when Differentiate Without Color is on.")
                }

                Section {
                    Toggle("Explain Classic mistakes", isOn: $classicCoaching)
                    Toggle("Deal automatically", isOn: $automaticDeals)
                } header: {
                    Text("Solo play")
                } footer: {
                    Text("Add cards when no trio remains. Time Attack always deals automatically. Choose 1, 3 or 5 minutes before starting. Each trio adds 3 seconds, up to 30 extra seconds per round.")
                }

                Section("Audio & Haptics") {
                    Toggle("Music", isOn: $musicEnabled)
                        .onChange(of: musicEnabled) { _, newValue in
                            music.setEnabled(newValue)
                        }
                    Toggle("Sound Effects", isOn: $soundEnabled)
                    Toggle("Haptic Feedback", isOn: $hapticsEnabled)
                }

                Section("Game Center") {
                    GameCenterRow(service: gameCenter)
                }

                Section("Help") {
                    NavigationLink("How to Play") {
                        RulesView()
                    }
                    if let onReplayTutorial {
                        Button {
                            onReplayTutorial()
                        } label: {
                            HStack {
                                Label("Replay tutorial", systemImage: "book.fill")
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(.tertiary)
                                    .font(.footnote)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Replay tutorial")
                        .accessibilityHint("Open the \(TutorialPuzzles.count) tutorial puzzles")
                    }
                    Link(destination: AppLinks.support) {
                        ExternalLinkRow(title: "Support", systemImage: "questionmark.circle")
                    }
                }

                Section("Legal") {
                    Link(destination: AppLinks.termsOfService) {
                        ExternalLinkRow(title: "Terms of Service", systemImage: "doc.text")
                    }
                    Link(destination: AppLinks.privacyPolicy) {
                        ExternalLinkRow(title: "Privacy Policy", systemImage: "lock.shield")
                    }
                }

                Section("About") {
                    LabeledContent("Version", value: "1.0")
                }
            }
            .boardBackground()
            .navigationTitle("Settings")
        }
    }
}

private struct GameCenterRow: View {
    let service: GameCenterService

    var body: some View {
        if service.isAuthenticated {
            authenticatedRow
        } else {
            unauthenticatedRow
        }
    }

    private var authenticatedRow: some View {
        Button {
            service.openDashboard()
        } label: {
            LabeledContent {
                Image(systemName: "arrow.up.right.square")
                    .foregroundStyle(.secondary)
                    .font(.footnote)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Open Game Center")
                        .foregroundStyle(.primary)
                    if let name = service.localPlayerDisplayName {
                        Text("Signed in as \(name)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open Game Center")
    }

    @ViewBuilder
    private var unauthenticatedRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Not signed in")
                .font(.subheadline.weight(.semibold))
            if let message = service.lastErrorMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            } else if !service.hasCompletedFirstAttempt {
                Text("Authenticating…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Game Center didn't sign you in. Open iOS Settings to verify your account.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 12) {
                Button("Retry", action: service.authenticate)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    Link("Open iOS Settings", destination: url)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private struct ExternalLinkRow: View {
    let title: String
    let systemImage: String

    var body: some View {
        HStack {
            Label(title, systemImage: systemImage)
                .foregroundStyle(.primary)
            Spacer()
            Image(systemName: "arrow.up.right.square")
                .foregroundStyle(.secondary)
                .font(.footnote)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
        .accessibilityHint("Opens \(title) in your browser")
        .accessibilityAddTraits(.isLink)
    }
}

#Preview {
    SettingsView()
        .environment(GameCenterService())
        .environment(MusicService())
}
