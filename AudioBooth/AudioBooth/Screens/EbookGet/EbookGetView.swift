import SwiftUI

/// Ebook Get: search the catalog through the Helper and fetch a book into Audiobookshelf.
///
/// Opened from the Library toolbar ("Get ebook": the Helper decides whether the book joins an
/// audiobook or goes to the Ebooks library) or from an audiobook's page ("Find ebook" and
/// "Replace ebook": the book becomes that audiobook's companion ebook).
struct EbookGetView: View {
  struct Audiobook: Hashable {
    let id: String
    let title: String
  }

  @Environment(\.appTheme) private var theme
  @Environment(\.dismiss) private var dismiss

  let audiobook: Audiobook?
  let replace: Bool

  @State private var query: String
  @State private var results: [EbookGet.Candidate] = []
  @State private var isSearching = false
  @State private var error: String?
  @State private var requesting: Set<String> = []
  @State private var didSearch = false

  private var service: EbookGet { EbookGet.shared }

  init(prefill: String = "", audiobook: Audiobook? = nil, replace: Bool = false) {
    self.audiobook = audiobook
    self.replace = replace
    _query = State(initialValue: prefill)
  }

  var body: some View {
    NavigationStack {
      List {
        if let audiobook {
          Section {
            Label {
              if replace {
                Text("Replacing the ebook of **\(audiobook.title)**")
              } else {
                Text("Finding an ebook for **\(audiobook.title)**")
              }
            } icon: {
              Image(systemName: replace ? "arrow.triangle.2.circlepath" : "link")
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
          }
          .listRowBackground(theme.colors.background.card)
        }

        if !service.fetches.isEmpty {
          Section("Getting") {
            ForEach(service.fetches) { fetch in
              FetchRow(fetch: fetch)
            }
          }
          .listRowBackground(theme.colors.background.card)
        }

        if let error {
          Section {
            Label(error, systemImage: "exclamationmark.triangle")
              .foregroundStyle(.red)
          }
          .listRowBackground(theme.colors.background.card)
        }

        if isSearching {
          Section {
            HStack(spacing: 12) {
              ProgressView()
              Text("Searching…").foregroundStyle(.secondary)
            }
          }
          .listRowBackground(theme.colors.background.card)
        } else if didSearch && results.isEmpty && error == nil {
          Section {
            Text("Nothing found. Try the title and the author's last name.")
              .foregroundStyle(.secondary)
          }
          .listRowBackground(theme.colors.background.card)
        }

        if !results.isEmpty {
          Section("Results") {
            ForEach(results) { candidate in
              CandidateRow(
                candidate: candidate,
                destination: destination(for: candidate),
                isInLibrary: candidate.inLibrary && !replace,
                isRequesting: requesting.contains(candidate.md5)
                  || service.fetches.contains { $0.md5 == candidate.md5 && !$0.isFinished },
                onGet: { get(candidate) },
                onOpen: {
                  if let itemID = candidate.itemId { open(itemID) }
                }
              )
            }
          }
          .listRowBackground(theme.colors.background.card)
        }
      }
      .scrollContentBackground(.hidden)
      .background(theme.colors.background.page.ignoresSafeArea())
      .navigationTitle(audiobook == nil ? "Get Ebook" : (replace ? "Replace Ebook" : "Find Ebook"))
      .navigationBarTitleDisplayMode(.inline)
      .searchable(
        text: $query,
        placement: .navigationBarDrawer(displayMode: .always),
        prompt: "Title and author"
      )
      .onSubmit(of: .search) { Task { await search() } }
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button(action: { dismiss() }) {
            Label("Close", systemImage: "xmark")
          }
          .tint(.primary)
        }
      }
      .task {
        await service.refresh()
        service.startPolling()
        if !query.isEmpty, !didSearch { await search() }
      }
    }
  }

  private func destination(for candidate: EbookGet.Candidate) -> String {
    if let audiobook { return "Attaches to \(audiobook.title)" }
    if let match = candidate.match, !match.hasEbook { return "Joins your audiobook \(match.title)" }
    return "Goes to your Ebooks library"
  }

  private func search() async {
    let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard text.count >= 2 else { return }
    isSearching = true
    error = nil
    defer {
      isSearching = false
      didSearch = true
    }
    do {
      results = try await service.search(text)
    } catch {
      results = []
      self.error = error.localizedDescription
    }
  }

  private func get(_ candidate: EbookGet.Candidate) {
    requesting.insert(candidate.md5)
    Task {
      defer { requesting.remove(candidate.md5) }
      do {
        try await service.get(candidate, others: results, audiobookID: audiobook?.id, replace: replace)
      } catch {
        Toast(error: error.localizedDescription).show()
      }
    }
  }

  private func open(_ itemID: String) {
    dismiss()
    service.open(itemID: itemID)
  }
}

private struct CandidateRow: View {
  let candidate: EbookGet.Candidate
  let destination: String
  let isInLibrary: Bool
  let isRequesting: Bool
  let onGet: () -> Void
  let onOpen: () -> Void

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      AsyncImage(url: candidate.coverURL) { image in
        image.resizable().aspectRatio(contentMode: .fill)
      } placeholder: {
        Image(systemName: "book.closed")
          .foregroundStyle(.secondary)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(.quaternary)
      }
      .frame(width: 48, height: 72)
      .clipShape(.rect(cornerRadius: 4))
      .accessibilityHidden(true)

      VStack(alignment: .leading, spacing: 3) {
        Text(candidate.title)
          .font(.subheadline.weight(.semibold))
          .lineLimit(2)
        Text(candidate.author)
          .font(.footnote)
          .foregroundStyle(.secondary)
          .lineLimit(1)
        Text(details)
          .font(.caption)
          .foregroundStyle(.secondary)
        if isInLibrary {
          Label("In your library", systemImage: "checkmark.circle.fill")
            .font(.caption.weight(.medium))
            .foregroundStyle(.green)
        } else {
          Text(destination)
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(2)
        }
      }

      Spacer(minLength: 8)

      Group {
        if isInLibrary {
          Button("Open", action: onOpen)
            .buttonStyle(.bordered)
        } else if isRequesting {
          ProgressView()
            .frame(width: 44, height: 44)
        } else {
          Button("Get", action: onGet)
            .buttonStyle(.borderedProminent)
        }
      }
      .controlSize(.small)
      .frame(minHeight: 44)
    }
    .padding(.vertical, 2)
  }

  private var details: String {
    [candidate.ext.uppercased(), candidate.size, candidate.year, candidate.language]
      .filter { !$0.isEmpty }
      .joined(separator: " · ")
  }
}

private struct FetchRow: View {
  let fetch: EbookGet.Fetch

  var body: some View {
    HStack(spacing: 12) {
      VStack(alignment: .leading, spacing: 3) {
        Text(fetch.name)
          .font(.subheadline.weight(.semibold))
          .lineLimit(2)
        Text(status)
          .font(.caption)
          .foregroundStyle(fetch.isFailed ? .red : .secondary)
          .lineLimit(3)
      }

      Spacer(minLength: 8)

      if fetch.isReady, let itemID = fetch.itemId {
        Button("Open") { EbookGet.shared.open(itemID: itemID) }
          .buttonStyle(.borderedProminent)
          .controlSize(.small)
          .frame(minHeight: 44)
      } else if fetch.isFailed || fetch.state == "Done" {
        Button {
          EbookGet.shared.dismiss(fetch)
        } label: {
          Image(systemName: "xmark.circle.fill")
            .foregroundStyle(.secondary)
            .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove from list")
      } else {
        ProgressView()
          .frame(width: 44, height: 44)
      }
    }
  }

  private var status: String {
    switch fetch.state {
    case "Done" where fetch.placed == "companion":
      let into = fetch.attachedTo.map { "Joined \($0)" } ?? "Joined its audiobook"
      return fetch.isReady ? into : into + " · waiting for Audiobookshelf"
    case "Done":
      let note = fetch.placeNote.nonEmpty.map { " (\($0))" } ?? ""
      return (fetch.isReady ? "In your Ebooks library" : "Waiting for Audiobookshelf") + note
    case "Error":
      return fetch.error.nonEmpty ?? "Failed"
    case "Downloading":
      guard let bytes = fetch.bytes, bytes > 0 else { return "Downloading" }
      return "Downloading · " + Int64(bytes).formatted(.byteCount(style: .file))
    default:
      return fetch.note.nonEmpty ?? fetch.state
    }
  }
}

extension Optional where Wrapped == String {
  fileprivate var nonEmpty: String? {
    guard let self, !self.isEmpty else { return nil }
    return self
  }
}

#Preview {
  EbookGetView(prefill: "Deep Work")
}
