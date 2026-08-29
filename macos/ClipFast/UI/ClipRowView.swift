import AppKit
import SwiftUI

/// One row in the history list, shared by the menu bar popover and the panel.
struct ClipRowView: View {
    let item: ClipItem
    /// 1…9 when the row can be triggered by a number key, `nil` otherwise.
    var shortcutIndex: Int?
    var isSelected: Bool = false

    var body: some View {
        HStack(spacing: 10) {
            if let data = item.imageData, let nsImage = NSImage(data: data) {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 28, height: 28)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            } else {
                Image(systemName: item.systemImageName)
                    .frame(width: 28, height: 28)
                    .foregroundStyle(isSelected ? Color.white : Color.accentColor)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(item.preview)
                    .lineLimit(1)
                    .font(.system(size: 13))
                Text(item.subtitle)
                    .lineLimit(1)
                    .font(.system(size: 10))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.8) : Color.secondary)
            }

            Spacer(minLength: 4)

            if item.isPinned {
                Image(systemName: "pin.fill")
                    .font(.caption2)
                    .foregroundStyle(isSelected ? Color.white : Color.orange)
            }

            if let shortcutIndex, shortcutIndex <= 9 {
                Text("\(shortcutIndex)")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(
                        RoundedRectangle(cornerRadius: 3)
                            .fill(isSelected ? Color.white.opacity(0.25) : Color.secondary.opacity(0.15))
                    )
                    .foregroundStyle(isSelected ? Color.white : Color.secondary)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isSelected ? Color.accentColor : Color.clear)
        )
        .contentShape(Rectangle())
    }
}
