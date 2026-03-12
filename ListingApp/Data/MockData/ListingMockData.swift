//
//  ListingMockData.swift
//  ListingApp
//

import Foundation

/// Multi-page mock data simulating a real paginated API.
///
/// **Vertical pagination** — 3 pages of sections:
///   Page 1 (token nil)    → "featured"(grid), "trending"(carousel), "editors"(stacked)
///   Page 2 (token "p2")   → "deals"(grid), "new-arrivals"(carousel), "recommended"(stacked)
///   Page 3 (token "p3")   → "clearance"(stacked), "seasonal"(grid)  — last page
///
/// **Horizontal carousel pagination**:
///   "trending"     page 1 (5 items) → page 2 (5 more, token "trending-p2") → exhausted
///   "new-arrivals" page 1 (5 items) → page 2 (5 more, token "arrivals-p2") → exhausted
enum ListingMockData {

    // MARK: - Vertical pages

    static let page1 = ListingPage(
        sections: [
            ListingSection(
                id: "section-featured",
                header: "Featured Products",
                items: makeItems(prefix: "product", sectionID: "section-featured",
                                 count: 5, badge: "NEW"),
                footer: "Curated picks just for you",
                layoutHint: "grid",
                isInitiallyExpanded: true
            ),
            ListingSection(
                id: "section-trending",
                header: "Trending Now",
                items: makeItems(prefix: "trending", sectionID: "section-trending",
                                 count: 5, badge: "HOT", startIndex: 1),
                footer: "Updated hourly",
                layoutHint: "carousel",
                isInitiallyExpanded: true,
                carouselNextPageToken: "trending-p2"
            ),
            ListingSection(
                id: "section-editors",
                header: "Editor's Choice",
                items: makeItems(prefix: "editors", sectionID: "section-editors", count: 5),
                footer: "Hand-picked by our team",
                layoutHint: "stacked",
                isInitiallyExpanded: false
            ),
        ],
        nextPageToken: "p2"
    )

    static let page2 = ListingPage(
        sections: [
            ListingSection(
                id: "section-deals",
                header: "Today's Deals",
                items: makeItems(prefix: "deal", sectionID: "section-deals",
                                 count: 6, badge: "SALE"),
                footer: "Limited time offers",
                layoutHint: "grid",
                isInitiallyExpanded: true
            ),
            ListingSection(
                id: "section-new-arrivals",
                header: "New Arrivals",
                items: makeItems(prefix: "arrival", sectionID: "section-new-arrivals",
                                 count: 5, badge: "NEW", startIndex: 1),
                footer: "Just landed this week",
                layoutHint: "carousel",
                isInitiallyExpanded: true,
                carouselNextPageToken: "arrivals-p2"
            ),
            ListingSection(
                id: "section-recommended",
                header: "Recommended",
                items: makeItems(prefix: "rec", sectionID: "section-recommended", count: 5),
                footer: "",
                layoutHint: "stacked",
                isInitiallyExpanded: true
            ),
        ],
        nextPageToken: "p3"
    )

    static let page3 = ListingPage(
        sections: [
            ListingSection(
                id: "section-clearance",
                header: "Clearance",
                items: makeItems(prefix: "clear", sectionID: "section-clearance",
                                 count: 4, badge: "80% OFF"),
                footer: "While supplies last",
                layoutHint: "stacked",
                isInitiallyExpanded: true
            ),
            ListingSection(
                id: "section-seasonal",
                header: "Seasonal Picks",
                items: makeItems(prefix: "season", sectionID: "section-seasonal", count: 4),
                footer: "",
                layoutHint: "grid",
                isInitiallyExpanded: true
            ),
        ],
        nextPageToken: nil   // ← last page
    )

    // MARK: - Carousel pages

    static let trendingPage2 = CarouselPage(
        sectionId: "section-trending",
        items: makeItems(prefix: "trending", sectionID: "section-trending",
                         count: 5, badge: "HOT", startIndex: 6),
        nextPageToken: nil
    )

    static let newArrivalsPage2 = CarouselPage(
        sectionId: "section-new-arrivals",
        items: makeItems(prefix: "arrival", sectionID: "section-new-arrivals",
                         count: 5, badge: "NEW", startIndex: 6),
        nextPageToken: nil
    )

    // MARK: - Token routing (simulates server-side cursor dispatch)

    static func sectionPage(for token: String) -> ListingPage? {
        switch token {
        case "p2": return page2
        case "p3": return page3
        default:   return nil
        }
    }

    static func carouselPage(sectionId: String, token: String) -> CarouselPage? {
        switch "\(sectionId)/\(token)" {
        case "section-trending/trending-p2":         return trendingPage2
        case "section-new-arrivals/arrivals-p2":     return newArrivalsPage2
        default: return nil
        }
    }

    // MARK: - Item factory

    static func makeItems(
        prefix: String,
        sectionID: String,
        count: Int,
        badge: String? = nil,
        startIndex: Int = 1
    ) -> [ListingItem] {
        (startIndex ..< startIndex + count).map { index in
            ListingItem(
                id: "\(prefix)-\(index)",
                title: "\(prefix.capitalized) Item \(index)",
                subtitle: "High quality product at a great value",
                imageURL: URL(string: "https://picsum.photos/seed/\(prefix)\(index)/300/200"),
                badge: badge,
                sectionID: sectionID
            )
        }
    }
}
