import SwiftUI
import UIKit

enum AppearancePreference: String, CaseIterable {
    case system, light, dark

    var label: String { rawValue.capitalized }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct ContentView: View {
    @StateObject private var records = RecordsManager.makeDefault()
    @State private var showUnsavedAlert = false
    @State private var personalBest: SessionRecord?
    @AppStorage("appearancePreference") private var appearance: AppearancePreference = .system
    @AppStorage("personalBestAlertsEnabled") private var personalBestAlertsEnabled = true

    var body: some View {
        TabView {
            NavigationStack { GamesHomeView() }
                .tabItem { Label("Games", systemImage: "square.grid.2x2") }
            NavigationStack { RecordsView() }
                .tabItem { Label("Records", systemImage: "chart.bar") }
            NavigationStack { SettingsView(appearance: $appearance) }
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .tint(.teal)
        .preferredColorScheme(appearance.colorScheme)
        .environmentObject(records)
        .overlay(alignment: .top) {
            if let personalBest {
                Label("New personal best · \(personalBest.score) points", systemImage: "trophy.fill")
                    .font(.subheadline.bold())
                    .padding(.vertical, 10).padding(.horizontal, 16)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
                    .padding(.horizontal, 16).padding(.top, 8)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .onChange(of: records.latestPersonalBest?.id) {
            guard personalBestAlertsEnabled, let best = records.latestPersonalBest else {
                personalBest = nil
                return
            }
            personalBest = best
            UIAccessibility.post(notification: .announcement, argument: "New personal best, \(best.score) points")
        }
        .task(id: personalBest?.id) {
            guard personalBest != nil else { return }
            do {
                try await Task.sleep(for: .seconds(4))
                personalBest = nil
            } catch is CancellationError {
                return
            } catch {
                personalBest = nil
            }
        }
        .onChange(of: records.pendingCount) { old, new in
            if new > old { showUnsavedAlert = true }
        }
        .alert("Result not saved", isPresented: $showUnsavedAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Open Records and tap Retry saving while the app remains open.")
        }
    }
}
