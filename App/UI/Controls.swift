import SwiftUI
import UIKit

struct RoundControlButton: View {
    let symbol: String
    let label: String
    var tint: Color = .primary
    var background: Color = Color(.systemBackground)
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 48, height: 48)
                .background(background.opacity(0.94), in: Circle())
                .overlay(Circle().stroke(Color.primary.opacity(0.10), lineWidth: 1))
                .shadow(color: .black.opacity(0.12), radius: 6, x: 0, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct StatusPill: View {
    let symbol: String
    let text: String
    var color: Color = .green

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).font(.caption.weight(.bold))
            Text(text).font(.subheadline.weight(.semibold)).lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.systemBackground).opacity(0.92), in: Capsule())
        .overlay(Capsule().stroke(Color.primary.opacity(0.10), lineWidth: 1))
        .shadow(color: .black.opacity(0.10), radius: 5, x: 0, y: 2)
    }
}
