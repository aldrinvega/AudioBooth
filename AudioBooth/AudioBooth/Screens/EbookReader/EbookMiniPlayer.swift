import Combine
import SwiftUI

/// Earmark's player pill: cover, elapsed / total and speed over a thin progress bar, then
/// skip back, play/pause (the theme's accent) and skip forward. Long-press and drag to scrub.
struct EbookMiniPlayer: View {
  @ObservedObject var player: BookPlayer.Model
  @Binding var scrubBarFrame: CGRect
  var accent: Color = .accentColor
  var onAccent: Color = .white
  let onTap: () -> Void

  @ObservedObject private var preferences = UserPreferences.shared

  @State private var width: CGFloat = 0
  @State private var lastDragLocationX: CGFloat?
  @State private var scrubbingSpeed: PlaybackProgressView.ScrubbingSpeed = .normal

  private var progress: PlaybackProgressView.Model { player.playbackProgress }

  var body: some View {
    HStack(spacing: 8) {
      if progress.isDragging {
        scrubber
      } else {
        Cover(url: player.coverURL)
          .frame(width: 46, height: 46)
          .clipShape(Circle())

        info

        controls
      }
    }
    .frame(height: 48)
    .padding(.leading, 10)
    .padding(.trailing, 8)
    .padding(.vertical, 10)
    .contentShape(.rect)
    .onGeometryChange(for: CGFloat.self) {
      $0.size.width
    } action: {
      width = $0
    }
    .onTapGesture {
      Haptics.impact(.medium)
      onTap()
    }
    .gesture(scrubGesture)
    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
  }

  private var info: some View {
    VStack(alignment: .leading, spacing: 7) {
      HStack(spacing: 0) {
        Text(verbatim: formatTime(progress.current))
          .fontWeight(.semibold)
        Text(verbatim: " / \(formatTime(progress.current + progress.remaining)) · \(speedText)")
          .foregroundStyle(.secondary)
      }
      .font(.footnote)
      .monospacedDigit()
      .lineLimit(1)
      .minimumScaleFactor(0.8)
      .accessibilityLabel(progress.totalTimeRemaining.accessibilityTimeRemaining)

      Capsule()
        .fill(.primary.opacity(0.12))
        .overlay(alignment: .leading) {
          GeometryReader { proxy in
            Capsule()
              .fill(accent)
              .frame(width: max(4, proxy.size.width * min(max(progress.progress, 0), 1)))
          }
        }
        .frame(height: 4)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var speedText: String {
    "\(player.speed.value.formatted(.number.precision(.fractionLength(0...2))))×"
  }

  private var scrubber: some View {
    VStack(spacing: 4) {
      Capsule()
        .fill(.secondary.opacity(0.3))
        .overlay(alignment: .leading) {
          Capsule()
            .fill(.tint)
            .frame(width: max(0, (width - 24) * progress.progress))
        }
        .frame(height: 6)
        .onGeometryChange(for: CGRect.self) {
          $0.frame(in: .global)
        } action: {
          scrubBarFrame = $0
        }

      HStack {
        Text(verbatim: formatTime(progress.current))
          .foregroundStyle(.secondary)

        Group {
          if let label = scrubbingSpeed.label {
            Text(label)
          } else {
            Text(progress.totalTimeRemaining.formattedTimeRemaining)
          }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .fontWeight(.medium)
        .frame(maxWidth: .infinity, alignment: .center)

        Text(verbatim: "-\(formatTime(progress.remaining))")
          .foregroundStyle(.secondary)
      }
      .font(.caption)
      .monospacedDigit()
    }
  }

  private var controls: some View {
    HStack(spacing: 4) {
      controlButton(systemImage: "gobackward.\(Int(preferences.skipBackwardInterval))") {
        Haptics.impact(.light)
        player.onSkipBackwardTapped(seconds: preferences.skipBackwardInterval)
      }
      .accessibilityLabel("Skip backward \(Int(preferences.skipBackwardInterval)) seconds")

      playButton
        .frame(width: 46, height: 46)
        .padding(.horizontal, 2)

      controlButton(systemImage: "goforward.\(Int(preferences.skipForwardInterval))") {
        Haptics.impact(.light)
        player.onSkipForwardTapped(seconds: preferences.skipForwardInterval)
      }
      .accessibilityLabel("Skip forward \(Int(preferences.skipForwardInterval)) seconds")
    }
    .foregroundStyle(.primary)
    .buttonStyle(.borderless)
  }

  private var playButton: some View {
    Button {
      Haptics.impact(.medium)
      player.onTogglePlaybackTapped()
    } label: {
      ZStack {
        Circle()
          .fill(accent)
          .aspectRatio(1, contentMode: .fit)

        if player.isLoading {
          ProgressView()
            .progressViewStyle(CircularProgressViewStyle(tint: onAccent))
            .scaleEffect(0.7)
        } else {
          Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
            .font(.system(size: 18))
            .foregroundColor(onAccent)
        }
      }
    }
    .disabled(player.isLoading)
    .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
  }

  private func controlButton(systemImage: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Image(systemName: systemImage)
        .font(.system(size: 20))
        .frame(width: 44, height: 44)
    }
  }

  private var scrubGesture: some Gesture {
    LongPressGesture(minimumDuration: 0.3)
      .sequenced(before: DragGesture(minimumDistance: 0))
      .onChanged { value in
        guard case .second(true, let drag) = value else { return }

        if !progress.isDragging {
          progress.isDragging = true
          Haptics.selection()
        }

        guard let drag else { return }

        let speed = PlaybackProgressView.ScrubbingSpeed(verticalOffset: -drag.translation.height)
        if speed != scrubbingSpeed {
          scrubbingSpeed = speed
          Haptics.selection()
        }

        if let lastDragLocationX, width > 0 {
          let delta = Double((drag.location.x - lastDragLocationX) / width) * speed.rate
          let newProgress = min(max(0, progress.progress + delta), 1)
          let total = progress.current + progress.remaining
          progress.progress = newProgress
          progress.current = total * newProgress
          progress.remaining = total - progress.current
        }

        lastDragLocationX = drag.location.x
      }
      .onEnded { _ in
        guard progress.isDragging else { return }
        progress.onProgressChanged(progress.progress)
        progress.isDragging = false
        lastDragLocationX = nil
        scrubbingSpeed = .normal
      }
  }

  private func formatTime(_ duration: TimeInterval) -> String {
    Duration.seconds(duration).formatted(.time(pattern: .hourMinuteSecond))
  }
}
