//
//  GridItemView.swift
//  ListingApp
//

import SwiftUI

// MARK: - View

struct GridItemView: View {

    let item: ItemViewModel
    let cache: any ImageCacheProtocol
    let onLike: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topTrailing) {
                CachedAsyncImage(
                    url: item.imageURL,
                    cache: cache,
                    content: { image in
                        image
                            .resizable()
                            .aspectRatio(1, contentMode: .fill)
                    },
                    placeholder: {
                        Color.gray.opacity(0.15)
                    }
                )
                .frame(height: 120)
                .clipped()
                .cornerRadius(8)

                VStack(alignment: .trailing, spacing: 4) {
                    LikeButton(isLiked: item.isLiked, onTap: onLike)
                        .padding(6)

                    if let badge = item.badge {
                        Text(badge)
                            .font(.caption2.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.red, in: Capsule())
                            .padding(.trailing, 6)
                    }
                }
            }

            Text(item.title)
                .font(.subheadline.bold())
                .lineLimit(2)
                .foregroundStyle(.primary)

            Text(item.subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(10)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }
}

// MARK: - Renderer conformance

struct GridItemRenderer: ItemViewRendering {
    @MainActor
    func render(item: ItemViewModel, cache: any ImageCacheProtocol, onLike: @escaping () -> Void) -> some View {
        GridItemView(item: item, cache: cache, onLike: onLike)
    }
}
