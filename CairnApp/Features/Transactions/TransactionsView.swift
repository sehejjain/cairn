import SwiftUI
import SwiftData
import CairnCore

/// Every transaction across every account, with search and one-tap filters.
///
/// The list is fed by ``TransactionsFeed``: a bounded window fetched with
/// `fetchLimit`, snapshotted to value rows, and expanded as the reader scrolls.
/// Search is debounced and the filter runs before the window is drawn.
struct TransactionsView: View {
    @Environment(AppModel.self) private var model

    @Query(
        sort: [
            SortDescriptor(\CairnSchemaV4.Category.sortOrder),
            SortDescriptor(\CairnSchemaV4.Category.createdAt),
        ]
    )
    private var categories: [CairnSchemaV4.Category]
    @Query(sort: \Tag.name)
    private var tags: [Tag]
    @Query(sort: [SortDescriptor(\Account.displayOrder)])
    private var accounts: [Account]

    @State private var feed: TransactionsFeed?
    @State private var filter = TransactionFilter()
    @State private var searchText = ""
    @State private var reviewCount: Int?

    enum QuickFilter: String, CaseIterable, Identifiable {
        case all, spending, income, pending, uncategorized
        var id: String { rawValue }
        var title: LocalizedStringKey {
            switch self {
            case .all: "All"
            case .spending: "Spending"
            case .income: "Income"
            case .pending: "Pending"
            case .uncategorized: "Needs category"
            }
        }
        var query: TransactionFilter.Quick {
            switch self {
            case .all: .all
            case .spending: .spending
            case .income: .income
            case .pending: .pending
            case .uncategorized: .uncategorized
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CairnTheme.Spacing.xl) {
                reviewInboxEntryPoint
                filterBar
                if let feed {
                    if feed.rows.isEmpty {
                        emptyState(feed)
                    } else {
                        TransactionDayList(
                            sections: feed.sections,
                            showsMonthHeaders: true,
                            onReachEnd: { feed.loadMore() }
                        )
                    }
                }
            }
            .cairnScreen(maxWidth: activityWidth)
        }
        .cairnScrollEdge()
        .cairnCanvas()
        .navigationTitle("Activity")
        .searchable(text: $searchText, prompt: "Merchant, note, tag, or category")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                filtersMenu
            }
            ToolbarItem(placement: .primaryAction) {
                NavigationLink { SharedExpensesView() } label: {
                    Label("Shared expenses", systemImage: "person.2")
                }
            }
        }
        .task {
            if feed == nil {
                feed = TransactionsFeed(container: model.container, filter: filter)
            }
        }
        .task(id: model.remoteStoreRevision) {
            let container = model.container
            let counter = await Task.detached(priority: .utility) {
                ReviewInboxCounter(modelContainer: container)
            }.value
            let saves = NotificationCenter.default.notifications(named: ModelContext.didSave)
            if let count = try? await counter.count(), !Task.isCancelled { reviewCount = count }
            for await _ in saves {
                guard !Task.isCancelled else { break }
                if let count = try? await counter.count(), !Task.isCancelled { reviewCount = count }
            }
        }
        // Debounce typing: cancel the pending update when the text changes
        // again, so the query only rebuilds after a pause.
        .task(id: searchText) {
            try? await Task.sleep(for: SearchDebounce.interval)
            guard !Task.isCancelled else { return }
            filter.searchText = SearchDebounce.normalize(searchText)
        }
        .onChange(of: filter) { _, newValue in
            feed?.filter = newValue
        }
        .onChange(of: model.historyProgressRevision) { _, _ in
            feed?.reload()
        }
        .onChange(of: model.remoteStoreRevision) { _, _ in
            feed?.reload()
        }
        .onChange(of: model.syncState) { _, state in
            if state != .syncing { feed?.reload() }
        }
    }

    private var reviewInboxEntryPoint: some View {
        NavigationLink {
            ReviewInboxView()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "tray.full")
                    .font(.body.weight(.medium))
                    .foregroundStyle(CairnTheme.accent)
                    .frame(width: 40, height: 40)
                    .background(CairnTheme.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Review inbox")
                        .font(.body.weight(.medium))
                    if reviewCount == 0 {
                        Text("All caught up")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else if let count = reviewCount {
                        Text("^[\(count) transaction](inflect: true) to review")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if let count = reviewCount, count > 0 {
                    Text(count.formatted())
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(CairnTheme.accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(CairnTheme.accent.opacity(0.10), in: Capsule())
                        .accessibilityHidden(true)
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
            .frame(minHeight: 52)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("reviewInboxEntry")
        .accessibilityHint((reviewCount ?? 0) > 0
                           ? "Review \(reviewCount ?? 0) transactions that need attention"
                           : "Review recently added transactions")
    }

    private var activityWidth: CGFloat {
        #if os(macOS)
        1_280
        #else
        920
        #endif
    }

    // MARK: - Filters

    private var filterBar: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    ForEach(QuickFilter.allCases) { quick in
                        quickFilterButton(quick)
                    }
                }
            }
            .background(alignment: .bottom) {
                Rectangle().fill(CairnTheme.hairline).frame(height: 1)
                    .allowsHitTesting(false)
            }
            if categoryFilter != nil || accountFilter != nil || tagFilter != nil {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        if let categoryFilter {
                            activeFilterChip(
                                categoryFilter.name,
                                systemImage: categoryFilter.symbolName,
                                tint: CairnTheme.color(hex: categoryFilter.colorHex)
                            ) {
                                filter.categoryID = nil
                            }
                        }
                        if let accountFilter {
                            activeFilterChip(
                                accountFilter.displayName, systemImage: "building.columns", tint: CairnTheme.accent
                            ) {
                                filter.accountID = nil
                            }
                        }
                        if let tagFilter {
                            activeFilterChip(
                                tagFilter.name,
                                systemImage: "tag.fill",
                                tint: CairnTheme.color(hex: tagFilter.colorHex)
                            ) {
                                filter.tagID = nil
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: filter.quick)
    }

    private func quickFilterButton(_ quick: QuickFilter) -> some View {
        Button {
            withAnimation(CairnTheme.Motion.quick) { filter.quick = quick.query }
        } label: {
            Text(quick.title)
                .font(.subheadline.weight(filter.quick == quick.query ? .semibold : .regular))
                .foregroundStyle(filter.quick == quick.query ? CairnTheme.accent : .secondary)
                .padding(.horizontal, 4)
                .frame(minWidth: 44, minHeight: 44)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(filter.quick == quick.query ? CairnTheme.accent : .clear)
                        .frame(height: 2)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("activityFilter.\(quick.rawValue)")
        .accessibilityAddTraits(filter.quick == quick.query ? .isSelected : [])
    }

    private func activeFilterChip(_ title: String, systemImage: String, tint: Color, clear: @escaping () -> Void) -> some View {
        Button(action: clear) {
            HStack(spacing: 5) {
                Image(systemName: systemImage).font(.caption.weight(.semibold))
                Text(title).font(.subheadline.weight(.semibold))
                Image(systemName: "xmark").font(.caption2.weight(.bold)).opacity(0.7)
            }
            .foregroundStyle(tint)
            .frame(minHeight: 44)
        }
        .buttonStyle(.glass(.regular))
        .tint(tint)
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }

    private var categoryFilter: CairnSchemaV4.Category? {
        categories.first { $0.persistentModelID == filter.categoryID }
    }

    private var accountFilter: Account? {
        accounts.first { $0.persistentModelID == filter.accountID }
    }

    private var tagFilter: Tag? {
        tags.first { $0.persistentModelID == filter.tagID }
    }

    private var filtersMenu: some View {
        Menu {
            Picker("Category", selection: categorySelection) {
                Text("All Categories").tag(CairnSchemaV4.Category?.none)
                ForEach(categories.filter { !$0.isArchived }) { category in
                    Label(category.name, systemImage: category.symbolName).tag(CairnSchemaV4.Category?.some(category))
                }
            }
            .pickerStyle(.menu)
            Picker("Account", selection: accountSelection) {
                Text("All Accounts").tag(Account?.none)
                ForEach(accounts) { account in
                    Text(account.displayName).tag(Account?.some(account))
                }
            }
            .pickerStyle(.menu)
            if !tags.isEmpty {
                Picker("Tag", selection: tagSelection) {
                    Text("All Tags").tag(Tag?.none)
                    ForEach(tags) { tag in
                        Text(tag.name).tag(Tag?.some(tag))
                    }
                }
                .pickerStyle(.menu)
            }
            if filter.isActive {
                Divider()
                Button("Clear Filters", systemImage: "xmark.circle") { clearFilters() }
            }
        } label: {
            Label(
                "Filter",
                systemImage: categoryFilter != nil || accountFilter != nil
                    ? "line.3.horizontal.decrease.circle.fill"
                    : "line.3.horizontal.decrease.circle"
            )
        }
    }

    private var categorySelection: Binding<CairnSchemaV4.Category?> {
        Binding(
            get: { categoryFilter },
            set: { filter.categoryID = $0?.persistentModelID }
        )
    }

    private var accountSelection: Binding<Account?> {
        Binding(
            get: { accountFilter },
            set: { filter.accountID = $0?.persistentModelID }
        )
    }

    private var tagSelection: Binding<Tag?> {
        Binding(
            get: { tagFilter },
            set: { filter.tagID = $0?.persistentModelID }
        )
    }

    private func clearFilters() {
        withAnimation(CairnTheme.Motion.quick) {
            filter = TransactionFilter()
            searchText = ""
        }
    }

    private var emptyMessage: LocalizedStringKey {
        "Try a different search or clear the filters."
    }

    // MARK: - Empty states

    @ViewBuilder
    private func emptyState(_ feed: TransactionsFeed) -> some View {
        if feed.isStoreEmpty {
            GetStartedEmptyState(
                systemImage: "list.bullet.rectangle",
                title: "No activity yet",
                message: "Sync a bank, add a manual account, or import a CSV to see transactions here."
            )
        } else {
            EmptyStateView(
                systemImage: "magnifyingglass",
                title: "Nothing matches",
                message: emptyMessage,
                actionTitle: filter.isActive ? "Clear filters" : nil
            ) {
                clearFilters()
            }
        }
    }
}

@ModelActor
private actor ReviewInboxCounter {
    func count() throws -> Int {
        try modelContext.fetchCount(FetchDescriptor<LedgerTransaction>(predicate: ReviewInboxItem.predicate))
    }
}
