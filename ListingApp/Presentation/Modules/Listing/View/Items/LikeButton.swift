//
//  LikeButton.swift
//  ListingApp
//

import SwiftUI

/// Reusable heart button used across all item layouts.
///
/// - Filled red heart when liked; hollow white heart with shadow when not liked.
/// - Animated scale bounce on toggle for satisfying tactile feedback.
/// - `.simultaneousGesture` is NOT used — callers wrap items in their own `Button`,
///   and `LikeButton` uses its own `Button` with `.buttonStyle(.plain)` to prevent
///   the parent tap from intercepting the like gesture.
struct LikeButton: View {

    let isLiked: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Image(systemName: isLiked ? "heart.fill" : "heart")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isLiked ? Color.red : Color.white)
                .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 1)
                .padding(6)
                .background(
                    Circle()
                        .fill(isLiked ? Color.white.opacity(0.9) : Color.black.opacity(0.25))
                )
                .scaleEffect(isLiked ? 1.15 : 1.0)
                .animation(.spring(response: 0.3, dampingFraction: 0.5), value: isLiked)
        }
        .buttonStyle(.plain)
    }
}
