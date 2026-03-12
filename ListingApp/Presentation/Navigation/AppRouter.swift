//
//  AppRouter.swift
//  ListingApp
//

import SwiftUI
import Observation

/// `@Observable` router that is the single source of truth for navigation state.
///
/// Navigation logic lives exclusively here — Views never push/pop directly.
/// Passed into VIPER Routers as a dependency via constructor injection.
@Observable
@MainActor
final class AppRouter {

    // MARK: - Navigation state

    var path: NavigationPath = NavigationPath()
    var presentedSheet: AppRoute?

    // MARK: - Push navigation

    func push(_ route: AppRoute) {
        path.append(route)
    }

    func pop() {
        guard !path.isEmpty else { return }
        path.removeLast()
    }

    func popToRoot() {
        path = NavigationPath()
    }

    // MARK: - Modal presentation

    func present(_ route: AppRoute) {
        presentedSheet = route
    }

    func dismissSheet() {
        presentedSheet = nil
    }

    // MARK: - View factory

    /// Called from `NavigationStack` destination and `.sheet` modifiers.
    @ViewBuilder
    func view(for route: AppRoute) -> some View {
        switch route {
        case .listing:
            // Resolved by ListingAssembly at root level
            Text("Listing")

        case .itemDetail(let id, let title):
            ItemDetailView(id: id, title: title)

        case .filter:
            FilterView(onDismiss: { [weak self] in self?.dismissSheet() })
        }
    }
}

// MARK: - Placeholder destination views

/// Replace with full VIPER modules as the app grows.
private struct ItemDetailView: View {
    let id: String
    let title: String

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(maxWidth: .infinity)
                    .frame(height: 250)
                    .cornerRadius(12)
                    .padding(.horizontal)

                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .font(.title2.bold())
                    Text("Item ID: \(id)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Full item detail module — wire in via VIPER assembly.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct FilterView: View {
    let onDismiss: () -> Void

    var body: some View {
        NavigationStack {
            List {
                Section("Sort by") {
                    Label("Price: Low to High", systemImage: "arrow.up")
                    Label("Price: High to Low", systemImage: "arrow.down")
                    Label("Newest First", systemImage: "clock")
                }
                Section("Category") {
                    Label("All", systemImage: "square.grid.2x2")
                    Label("Electronics", systemImage: "bolt")
                    Label("Clothing", systemImage: "tshirt")
                }
            }
            .navigationTitle("Filter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { onDismiss() }
                }
            }
        }
    }
}
