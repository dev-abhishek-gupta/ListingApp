//
//  CarouselItemView.swift
//  ListingApp
//

import SwiftUI

// MARK: - View

struct CarouselItemView: View {

    let item: ItemViewModel
    let cache: any ImageCacheProtocol
    let onLike: () -> Void

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            CachedAsyncImage(
                url: item.imageURL,
                cache: cache,
                content: { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                },
                placeholder: {
                    Color.gray.opacity(0.15)
                }
            )
            .frame(width: 220, height: 160)
            .clipped()

            // Gradient overlay for text legibility
            LinearGradient(
                colors: [.clear, .black.opacity(0.65)],
                startPoint: .center,
                endPoint: .bottom
            )

            // Like button — top-right corner over the image
            LikeButton(isLiked: item.isLiked, onTap: onLike)
                .padding(8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)

            VStack(alignment: .leading, spacing: 3) {
                if let badge = item.badge {
                    Text(badge)
                        .font(.caption2.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.orange, in: Capsule())
                }

                Text(item.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Text(item.subtitle)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(1)
            }
            .padding(10)
        }
        .frame(width: 220, height: 160)
        .cornerRadius(14)
        .shadow(color: .black.opacity(0.15), radius: 6, x: 0, y: 3)
    }
}

// MARK: - Renderer conformance

struct CarouselItemRenderer: ItemViewRendering {
    @MainActor
    func render(item: ItemViewModel, cache: any ImageCacheProtocol, onLike: @escaping () -> Void) -> some View {
        CarouselItemView(item: item, cache: cache, onLike: onLike)
    }
}
