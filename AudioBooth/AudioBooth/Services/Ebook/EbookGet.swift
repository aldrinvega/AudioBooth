import API
import Foundation
import SimpleKeychain
import SwiftUI

/// Ebook Get: finding an ebook in the catalog and asking the Helper to fetch it into
/// Audiobookshelf (GLOSSARY.md, docs/adr/0001). The app never keeps what it fetches; the
/// book arrives through Audiobookshelf, as a companion ebook of its audiobook or in the
/// Ebooks library, and is opened from there.
@Observable
final class EbookGet {
  static let shared = EbookGet()

  nonisolated struct Candidate: Decodable, Identifiable, Hashable, Sendable {
    nonisolated struct Match: Decodable, Hashable, Sendable {
      let itemId: String
      let title: String
      let hasEbook: Bool
    }

    let md5: String
    let title: String
    let author: String
    let ext: String
    let size: String
    let year: String
    let language: String
    let pages: String
    let cover: String
    let match: Match?
    let inLibrary: Bool
    let itemId: String?

    var id: String { md5 }
    var coverURL: URL? { cover.isEmpty ? nil : URL(string: cover) }
  }

  nonisolated struct Fetch: Decodable, Identifiable, Hashable, Sendable {
    let md5: String
    let name: String
    let state: String
    let error: String?
    let bytes: Int?
    let note: String?
    let placed: String?
    let itemId: String?
    let attachedTo: String?
    let placeNote: String?

    var id: String { md5 }
    var isFinished: Bool { state == "Done" || state == "Error" }
    var isFailed: Bool { state == "Error" }
    /// Fetched and placed, and Audiobookshelf has scanned it: it can be opened.
    var isReady: Bool { state == "Done" && itemId != nil }
  }

  enum Failure: LocalizedError {
    case notConfigured
    case helper(String)

    var errorDescription: String? {
      switch self {
      case .notConfigured: "Set up the Helper in Settings › Ebooks first."
      case .helper(let message): message
      }
    }
  }

  private(set) var fetches: [Fetch] = []

  var helperURL: String {
    didSet { UserDefaults.standard.set(helperURL, forKey: Keys.helperURL) }
  }

  var helperKey: String {
    didSet {
      if helperKey.isEmpty {
        try? keychain.deleteItem(forKey: Keys.helperKey)
      } else {
        try? keychain.set(helperKey, forKey: Keys.helperKey)
      }
    }
  }

  var isConfigured: Bool { baseURL != nil && !helperKey.isEmpty }

  @ObservationIgnored private let keychain = SimpleKeychain(service: "me.jgrenier.AudioBS.helper")
  @ObservationIgnored private var requested: Set<String> {
    didSet { UserDefaults.standard.set(Array(requested), forKey: Keys.requested) }
  }
  @ObservationIgnored private var announced: Set<String> = []
  @ObservationIgnored private var pollTask: Task<Void, Never>?

  private enum Keys {
    static let helperURL = "ebookGet.helperURL"
    static let helperKey = "helperKey"
    static let requested = "ebookGet.requested"
  }

  private init() {
    helperURL = UserDefaults.standard.string(forKey: Keys.helperURL) ?? ""
    helperKey = (try? SimpleKeychain(service: "me.jgrenier.AudioBS.helper").string(forKey: Keys.helperKey)) ?? ""
    requested = Set(UserDefaults.standard.stringArray(forKey: Keys.requested) ?? [])
  }

  private var baseURL: URL? {
    let trimmed = helperURL.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let url = URL(string: trimmed), url.scheme?.hasPrefix("http") == true, url.host() != nil else {
      return nil
    }
    return url
  }

  // MARK: - Helper calls

  private func call<T: Decodable>(_ path: String, _ query: [String: String], as type: T.Type) async throws -> T {
    guard let baseURL, !helperKey.isEmpty else { throw Failure.notConfigured }
    var components = URLComponents(url: baseURL.appending(path: "ebooks/\(path)"), resolvingAgainstBaseURL: false)
    components?.queryItems = (query.merging(["key": helperKey]) { $1 })
      .sorted { $0.key < $1.key }
      .map { URLQueryItem(name: $0.key, value: $0.value) }
    guard let url = components?.url else { throw Failure.helper("Bad Helper address") }

    var request = URLRequest(url: url)
    request.timeoutInterval = path == "search" ? 60 : 20
    let (data, response) = try await URLSession.shared.data(for: request)
    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
    guard status == 200 else {
      if status == 401 { throw Failure.helper("The Helper key isn't right.") }
      let message = (try? JSONDecoder().decode([String: String].self, from: data))?["error"]
      throw Failure.helper(message ?? "The Helper answered \(status).")
    }
    return try JSONDecoder().decode(T.self, from: data)
  }

  private struct SearchReply: Decodable { let results: [Candidate] }
  private struct FetchesReply: Decodable { let downloads: [Fetch] }
  private struct GetReply: Decodable { let md5: String }

  func search(_ query: String) async throws -> [Candidate] {
    try await call("search", ["q": query], as: SearchReply.self).results
  }

  /// Checks the Helper address and key.
  func testConnection() async throws {
    _ = try await call("downloads", [:], as: FetchesReply.self)
  }

  /// Asks the Helper to fetch `candidate`. With `audiobookID` (Find ebook on an audiobook's
  /// page) it becomes that audiobook's companion ebook; otherwise the Helper decides.
  /// Other copies of the same book in `others` are tried if this one fails.
  func get(_ candidate: Candidate, others: [Candidate] = [], audiobookID: String? = nil, replace: Bool = false)
    async throws
  {
    let alternates =
      others
      .filter { $0.md5 != candidate.md5 && $0.title.lowercased() == candidate.title.lowercased() }
      .prefix(6)
      .map { "\($0.md5):\($0.ext)" }
      .joined(separator: ",")
    var query = [
      "md5": candidate.md5, "title": candidate.title, "author": candidate.author,
      "ext": candidate.ext, "pages": candidate.pages, "alts": alternates,
    ]
    if let audiobookID { query["item"] = audiobookID }
    if replace { query["replace"] = "1" }
    _ = try await call("get", query, as: GetReply.self)
    requested.insert(candidate.md5)
    announced.remove(candidate.md5)
    await refresh()
    startPolling()
  }

  func refresh() async {
    guard isConfigured, !requested.isEmpty,
      let all = try? await call("downloads", [:], as: FetchesReply.self).downloads
    else { return }
    let mine = all.filter { requested.contains($0.md5) }
    for fetch in mine where fetch.isReady && !announced.contains(fetch.md5) && fetches.contains(where: {
      $0.md5 == fetch.md5 && !$0.isReady
    }) {
      announceReady(fetch)
    }
    announced.formUnion(mine.filter(\.isReady).map(\.md5))
    fetches = mine
  }

  func startPolling() {
    guard pollTask == nil else { return }
    pollTask = Task { [weak self] in
      while let self, !Task.isCancelled {
        await self.refresh()
        if self.fetches.allSatisfy({ $0.isReady || $0.isFailed }) { break }
        try? await Task.sleep(for: .seconds(3))
      }
      self?.pollTask = nil
    }
  }

  func dismiss(_ fetch: Fetch) {
    requested.remove(fetch.md5)
    fetches.removeAll { $0.md5 == fetch.md5 }
  }

  /// A catalog search for an audiobook: its short title (no subtitle or "(Unabridged)") and author.
  static func searchText(title: String, author: String?) -> String {
    var short = title.components(separatedBy: ":").first ?? title
    short = short.replacingOccurrences(of: #"\s*[\(\[][^\)\]]*[\)\]]"#, with: "", options: .regularExpression)
    return [short, author ?? ""]
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
      .joined(separator: " ")
  }

  // MARK: - Opening

  /// Opens a book that Audiobookshelf holds straight in the Reader.
  func open(itemID: String) {
    Task {
      do {
        let book = try await Audiobookshelf.shared.books.fetch(id: itemID)
        PlayerManager.shared.openRemoteBookAsEbook(book)
      } catch {
        Toast(error: "Couldn't open the book: \(error.localizedDescription)").show()
      }
    }
  }

  private func announceReady(_ fetch: Fetch) {
    guard let itemID = fetch.itemId else { return }
    let title = fetch.name.components(separatedBy: " - ").first ?? fetch.name
    Toast(success: "Ready to read: \(title)", action: ("Open", { [weak self] in self?.open(itemID: itemID) })).show()
  }
}
