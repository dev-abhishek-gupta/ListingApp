//
//  StackedItemView.swift
//  ListingApp
//

import SwiftUI

// MARK: - View

struct StackedItemView: View {

    let item: ItemViewModel
    let cache: any ImageCacheProtocol
    let onLike: () -> Void

    var body: some View {
        HStack(spacing: 12) {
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
            .frame(width: 72, height: 72)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top) {
                    Text(item.title)
                        .font(.subheadline.bold())
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if let badge = item.badge {
                        Text(badge)
                            .font(.caption2.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.blue, in: Capsule())
                    }
                }

                Text(item.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            // Like button on trailing edge of the row
            LikeButton(isLiked: item.isLiked, onTap: onLike)
        }
        .padding(.vertical, 6)
    }
}

// MARK: - Renderer conformance

struct StackedItemRenderer: ItemViewRendering {
    @MainActor
    func render(item: ItemViewModel, cache: any ImageCacheProtocol, onLike: @escaping () -> Void) -> some View {
        StackedItemView(item: item, cache: cache, onLike: onLike)
    }
}
