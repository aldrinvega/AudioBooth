import SwiftUI

// The Reader's controls in the Earmark design ("Glass Audiobook Reader"): a glass bar at the
// top (close, chapter and page, read-along, Aa, chapters) and a glass pill at the bottom: the
// player for a book with audio, or chapter progress for a standalone ebook.

extension View {
  /// Earmark's frosted glass: Liquid Glass on iOS 26, a material with a hairline elsewhere.
  @ViewBuilder
  func earmarkGlass<S: Shape>(in shape: S) -> some View {
    if #available(iOS 26.0, *) {
      glassEffect(.regular, in: shape)
    } else {
      background(.ultraThinMaterial, in: shape)
        .overlay(shape.stroke(.white.opacity(0.35), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.12), radius: 14, y: 6)
    }
  }
}

struct EarmarkTopBar: View {
  @ObservedObject var model: EbookReaderView.Model
  let accent: Color
  let onClose: () -> Void
  let onSettings: () -> Void

  @ObservedObject private var playerManager = PlayerManager.shared

  var body: some View {
    HStack(spacing: 2) {
      iconButton("Close", systemImage: "chevron.down", action: onClose)

      VStack(spacing: 1) {
        Text(chapterTitle)
          .font(.subheadline.weight(.semibold))
          .lineLimit(1)
        if let subtitle {
          Text(subtitle)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .monospacedDigit()
        }
      }
      .frame(maxWidth: .infinity)
      .contentShape(.rect)
      .onTapGesture { model.onProgressTapped() }
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(.isButton)

      if model.supportsReadAlong, !model.isLoading {
        Button(action: model.onReadAlongTapped) {
          readAlongIcon
            .font(.system(size: 17, weight: .medium))
            .frame(width: 44, height: 44)
            .contentShape(.rect)
        }
        .foregroundStyle(isReadAlongActive ? accent : .primary)
        .accessibilityLabel("Read Along")
      }

      if model.supportsSettings, !model.isLoading {
        Button(action: onSettings) {
          Text("Aa")
            .font(.custom("Newsreader", size: 19, relativeTo: .body).weight(.medium))
            .frame(width: 44, height: 44)
            .contentShape(.rect)
        }
        .accessibilityLabel("Text settings")
      }

      if model.chapters != nil, !model.isLoading {
        iconButton("Chapters", systemImage: "list.bullet") { model.onTableOfContentsTapped() }
      }
    }
    .foregroundStyle(.primary)
    .buttonStyle(.plain)
    .padding(.horizontal, 6)
    .frame(height: 56)
    .earmarkGlass(in: Capsule())
    .padding(.horizontal, 14)
    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
  }

  private var chapterTitle: String {
    if model.isLoading { return String(localized: "Opening…") }
    return model.chapterProgress?.chapterTitle ?? model.bookTitle ?? ""
  }

  private var subtitle: String? {
    var parts: [String] = []
    if let title = model.bookTitle, model.chapterProgress?.chapterTitle != nil { parts.append(title) }
    if let page = model.page {
      parts.append(String(localized: "p. \(page.current) of \(page.total)"))
    } else if !model.isLoading {
      parts.append(model.progress.formatted(.percent.precision(.fractionLength(0))))
    }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }

  private var isReadAlongActive: Bool {
    if model.isFollowingMediaOverlay { return playerManager.isPlaying }
    return model.readAlong?.status.isActive == true
  }

  @ViewBuilder
  private var readAlongIcon: some View {
    switch model.readAlong?.status {
    case .preparing:
      ProgressView().controlSize(.small)
    case .locating:
      Image(systemName: "waveform.badge.magnifyingglass")
    case .failed:
      Image(systemName: "waveform.badge.exclamationmark")
    default:
      Image(systemName: "waveform")
        .symbolEffect(.variableColor.iterative, options: .repeating, isActive: isReadAlongActive)
    }
  }

  private func iconButton(_ label: LocalizedStringKey, systemImage: String, action: @escaping () -> Void)
    -> some View
  {
    Button(action: action) {
      Image(systemName: systemImage)
        .font(.system(size: 17, weight: .semibold))
        .frame(width: 44, height: 44)
        .contentShape(.rect)
    }
    .accessibilityLabel(label)
  }
}

/// A standalone ebook has no audio: the bottom pill shows where you are in the book.
struct EarmarkProgressPill: View {
  @ObservedObject var model: EbookReaderView.Model
  let accent: Color

  var body: some View {
    HStack(spacing: 12) {
      VStack(alignment: .leading, spacing: 6) {
        Text(model.chapterProgress?.chapterTitle ?? model.bookTitle ?? "")
          .font(.footnote.weight(.semibold))
          .lineLimit(1)
        GeometryReader { proxy in
          Capsule()
            .fill(.primary.opacity(0.12))
            .overlay(alignment: .leading) {
              Capsule()
                .fill(accent)
                .frame(width: max(4, proxy.size.width * min(max(model.progress, 0), 1)))
            }
        }
        .frame(height: 4)
      }

      Text(position)
        .font(.caption.weight(.medium))
        .foregroundStyle(.secondary)
        .monospacedDigit()
    }
    .padding(.horizontal, 18)
    .frame(height: 52)
    .earmarkGlass(in: Capsule())
    .contentShape(.rect)
    .onTapGesture { model.onProgressTapped() }
    .accessibilityElement(children: .combine)
  }

  private var position: String {
    if let page = model.page { return String(localized: "\(page.current) of \(page.total)") }
    return model.progress.formatted(.percent.precision(.fractionLength(0)))
  }
}
