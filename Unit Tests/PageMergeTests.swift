import Testing

struct PageMergeTests {
    private struct Item: Identifiable, Equatable {
        let id: Int
        var version = 1
    }

    @Test func keptOlderPages() {
        let merge = PageMerge(refreshed: items(6, 5, 4, version: 2), existing: items(5, 4, 3, 2), hasMore: true)
        #expect(merge.items == items(6, 5, 4, version: 2) + items(3, 2))
        #expect(merge.keptOlderItems)
    }

    @Test func restartedAfterGap() {
        let merge = PageMerge(refreshed: items(9, 8), existing: items(5, 4), hasMore: true)
        #expect(merge.items == items(9, 8))
        #expect(!merge.keptOlderItems)
    }

    @Test func droppedDeletedItemsWithoutMorePages() {
        let merge = PageMerge(refreshed: items(3), existing: items(3, 2), hasMore: false)
        #expect(merge.items == items(3))
        #expect(!merge.keptOlderItems)
    }

    @Test func skippedRepeatedItems() {
        #expect(PageMerge.appending(items(3, 2, 1), to: items(4, 3)) == items(4, 3, 2, 1))
    }

    private func items(_ ids: Int..., version: Int = 1) -> [Item] {
        ids.map { Item(id: $0, version: version) }
    }
}
