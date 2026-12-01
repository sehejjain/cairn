import Foundation
import SwiftData
import Testing
@testable import CairnCore

@Suite("Review Inbox")
struct ReviewInboxTests {
    @Test("Uncategorized and new rows explain why they need review")
    func reasonsForNewUncategorizedRow() {
        let item = ReviewInboxItem(row: row(categoryName: nil, reviewedAt: nil))

        #expect(item?.reasons == [.uncategorized, .notReviewed])
        #expect(item?.primaryReason == .uncategorized)
    }

    @Test("A changed row is included after it was reviewed")
    func changedAfterReview() {
        let reviewed = Date(timeIntervalSince1970: 100)
        let item = ReviewInboxItem(
            row: row(
                categoryName: "Food",
                reviewedAt: reviewed,
                modifiedAt: Date(timeIntervalSince1970: 101)
            )
        )

        #expect(item?.reasons == [.changedSinceReview])
    }

    @Test("Reviewed, categorized rows stay out and ignored rows never appear")
    func completedRowsStayOut() {
        let date = Date(timeIntervalSince1970: 100)
        #expect(ReviewInboxItem(row: row(categoryName: "Food", reviewedAt: date, modifiedAt: date)) == nil)
        #expect(ReviewInboxItem(row: row(categoryName: nil, reviewedAt: nil, isIgnored: true)) == nil)
    }

    @Test("Stored inbox count matches the displayed reasons")
    @MainActor
    func storedInboxCountMatchesReasons() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let schema = Schema(versionedSchema: CairnSchemaV6.self)
        let configuration = ModelConfiguration(schema: schema, url: directory.appendingPathComponent("Inbox.store"),
                                               cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: configuration)
        let context = container.mainContext
        let date = Date(timeIntervalSince1970: 100)
        let category = CairnCore.Category(name: "Food")
        let transferCategory = CairnCore.Category(name: "Transfers")
        context.insert(category)
        context.insert(transferCategory)

        func insert(_ id: String, reviewed: Bool = true, category: CairnCore.Category? = nil,
                    changed: Bool = false, ignored: Bool = false, transfer: Bool = false) {
            let transaction = LedgerTransaction(bankTransactionID: id, payeeDescription: id, amountMinorUnits: -500)
            transaction.reviewedAt = reviewed ? date : nil
            transaction.modifiedAt = changed ? date.addingTimeInterval(1) : date
            transaction.userCategory = category
            transaction.isIgnored = ignored
            transaction.isTransfer = transfer
            context.insert(transaction)
        }

        insert("new", reviewed: false, category: category)
        insert("uncategorized")
        insert("changed", category: category, changed: true)
        insert("completed", category: category)
        insert("ignored", reviewed: false, ignored: true)
        insert("transfer flag", transfer: true)
        insert("transfer category", category: transferCategory)
        insert("new transfer", reviewed: false, transfer: true)
        try context.save()

        let expected = ReviewInboxItem.items(from: try context.fetch(FetchDescriptor<LedgerTransaction>()).map { $0.rowValue() })
        let filtered = FetchDescriptor<LedgerTransaction>(predicate: ReviewInboxItem.predicate)
        #expect(expected.count == 4)
        #expect(try context.fetchCount(filtered) == expected.count)
        #expect(try Set(context.fetch(filtered).map(\.persistentModelID)) == Set(expected.compactMap(\.row.persistentID)))
    }

    private func row(
        categoryName: String?,
        reviewedAt: Date?,
        modifiedAt: Date = Date(timeIntervalSince1970: 100),
        isIgnored: Bool = false
    ) -> TransactionRowValue {
        TransactionRowValue(
            id: UUID().uuidString,
            persistentID: nil,
            payeeDescription: "Coffee",
            amountMinorUnits: -500,
            currency: .usd,
            effectiveDate: Date(timeIntervalSince1970: 1),
            isPending: false,
            isIgnored: isIgnored,
            isTransfer: false,
            reviewedAt: reviewedAt,
            modifiedAt: modifiedAt,
            countsAsTransfer: false,
            categoryName: categoryName,
            categorySymbolName: categoryName == nil ? nil : "fork.knife",
            categoryColorHex: nil,
            accountName: "Checking",
            tagNames: []
        )
    }
}
