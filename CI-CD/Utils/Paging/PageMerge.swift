import Foundation

/// Combines a refreshed first page with items loaded earlier, both ordered from newest to oldest
struct PageMerge<Item: Identifiable> {
    let items: [Item]
    /// Whether older pages were kept, so loading must continue from the previous position
    let keptOlderItems: Bool

    init(refreshed: [Item], existing: [Item], hasMore: Bool) {
        let refreshedIDs = Set(refreshed.map(\.id))

        // Without an overlap there may be a gap between the lists, so start over
        guard hasMore, let lastOverlap = existing.lastIndex(where: { refreshedIDs.contains($0.id) }) else {
            items = refreshed
            keptOlderItems = false
            return
        }

        let older = existing[(lastOverlap + 1)...]
        items = refreshed + older
        keptOlderItems = !older.isEmpty
    }

    /// Adds an older page, skipping items that moved between pages
    static func appending(_ page: [Item], to existing: [Item]) -> [Item] {
        let existingIDs = Set(existing.map(\.id))
        return existing + page.filter { !existingIDs.contains($0.id) }
    }
}
