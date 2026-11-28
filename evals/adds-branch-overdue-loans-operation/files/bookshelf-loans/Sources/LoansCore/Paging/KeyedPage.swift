#if canImport(FoundationEssentials)
package import FoundationEssentials
#else
package import Foundation
#endif

/// One page of a list read by key, and the token that reads the next page, if another follows.
package struct KeyedPage<Item: Sendable>: Sendable {
    package let items: [Item]
    package let nextPageToken: UUID?

    package init(items: [Item], nextPageToken: UUID?) {
        self.items = items
        self.nextPageToken = nextPageToken
    }
}
