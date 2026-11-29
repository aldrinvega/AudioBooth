import Foundation

/// The app group the app shares with its widgets and Watch app.
///
/// App Store and Xcode builds use `group.me.jgrenier.audioBS`. Sideloading tools that
/// re-sign the app with a free Apple ID either register the group under a new name and
/// list it in the Info.plist key `ALTAppGroups`, or leave app groups out entirely. In the
/// last case everything is kept inside the app's own container instead.
public enum AppGroup {
  public static let defaultIdentifier = "group.me.jgrenier.audioBS"

  public static let identifier: String = {
    if let groups = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String],
      let group = groups.first(where: { $0.hasPrefix(defaultIdentifier) }) ?? groups.first
    {
      return group
    }
    return defaultIdentifier
  }()

  public static let containerURL: URL = {
    if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) {
      return url
    }
    let fallback = URL.applicationSupportDirectory.appending(path: "AppGroup", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: fallback, withIntermediateDirectories: true)
    return fallback
  }()
}
