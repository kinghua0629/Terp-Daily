import SwiftData
import SwiftUI

/// Sheet to save the current query and filter combination, seeding existing matches to prevent backlog spam.
@MainActor
struct SaveSearchSheet: View {
    @Environment(AppSettings.self) private var settings
    @Environment(CalendarAccess.self) private var calendar
    @Environment(\.dismiss) private var dismiss
    @Query private var articles: [Article]

    let query: String
    let filters: FeedFilters
    let scope: FeedCategory?

    @State private var name: String
    @State private var alertsEnabled = false

    init(query: String, filters: FeedFilters, scope: FeedCategory?) {
        self.query = query
        self.filters = filters
        self.scope = scope
        _name = State(initialValue: SavedSearch.suggestedName(query: query, filters: filters, scope: scope))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Search") {
                    TextField("Name", text: $name)
                    let summary = previewSearch.filterSummary
                    if !summary.isEmpty {
                        Text(summary).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Section {
                    Toggle("Alert for New Matches", systemImage: "bell.badge", isOn: $alertsEnabled)
                } footer: {
                    Text(
                        "Checks for new matches when the app refreshes. Existing items won’t trigger alerts. Respects Settings → Notifications."
                    )
                }
            }
            .navigationTitle("Save Search")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private var previewSearch: SavedSearch {
        SavedSearch(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            query: query.trimmingCharacters(in: .whitespacesAndNewlines),
            filters: filters,
            scope: scope,
            alertsEnabled: alertsEnabled)
    }

    private func save() {
        var search = previewSearch
        // Not just what the list showed: All hides categories outside the user's interests, but a search covers them.
        search.seenArticleIDs = search.matchIDs(
            in: articles, schedule: calendar.schedule, disabledSourceIDs: settings.disabledSourceIDs)
        settings.savedSearches.append(search)
        dismiss()
    }
}

/// Manages saved searches and their per-search alert toggles.
@MainActor
struct SavedSearchesView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(CalendarAccess.self) private var calendar
    @Query private var articles: [Article]

    var body: some View {
        @Bindable var settings = settings
        Form {
            if settings.savedSearches.isEmpty {
                ContentUnavailableView(
                    "No Saved Searches",
                    systemImage: "magnifyingglass",
                    description: Text("Filter or search any tab, then choose Save Search to keep it here."))
            } else {
                Section {
                    ForEach($settings.savedSearches) { $search in
                        let matchIDs = currentMatchIDs(for: search)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(search.name).font(.headline)
                                    let summary = search.filterSummary
                                    if !summary.isEmpty {
                                        Text(summary).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Text("\(matchIDs.count) current matches")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Toggle("Alert for New Matches", isOn: alertBinding(for: $search, matchIDs: matchIDs))
                                    .labelsHidden()
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .onDelete { settings.savedSearches.remove(atOffsets: $0) }
                } header: {
                    Text("Saved Searches")
                } footer: {
                    Text("Turn on the switch next to a search to get an alert when a refresh finds new matches.")
                }
            }
        }
        .navigationTitle("Saved Searches")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func currentMatchIDs(for search: SavedSearch) -> Set<String> {
        search.matchIDs(
            in: articles, schedule: calendar.schedule, disabledSourceIDs: settings.disabledSourceIDs)
    }

    private func alertBinding(for search: Binding<SavedSearch>, matchIDs: Set<String>) -> Binding<Bool> {
        Binding {
            search.wrappedValue.alertsEnabled
        } set: { enabled in
            search.wrappedValue.alertsEnabled = enabled
            if enabled {
                // Seed current matches so turning alerts on never dumps a backlog.
                search.wrappedValue.seenArticleIDs.formUnion(matchIDs)
            }
        }
    }
}
