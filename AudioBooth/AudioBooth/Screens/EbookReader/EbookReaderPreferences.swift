import Combine
import CoreText
import Foundation
import ReadiumNavigator
import ReadiumShared
import SwiftUI

enum EbookTapAction: String, CaseIterable, Identifiable, Codable {
  case previousPage
  case nextPage
  case playPause
  case jumpForward
  case jumpBackward
  case autoScrollPlayPause

  var id: String { rawValue }

  var label: LocalizedStringResource {
    switch self {
    case .previousPage: "Previous Page"
    case .nextPage: "Next Page"
    case .playPause: "Play / Pause"
    case .jumpForward: "Jump Forward"
    case .jumpBackward: "Jump Backward"
    case .autoScrollPlayPause: "Auto Scroll Play / Pause"
    }
  }

  var color: SwiftUI.Color {
    switch self {
    case .previousPage: .blue
    case .nextPage: .green
    case .playPause: .purple
    case .jumpForward: .orange
    case .jumpBackward: .orange
    case .autoScrollPlayPause: .teal
    }
  }
}

struct EbookTapZone: Identifiable, Codable {
  var id: UUID
  var action: EbookTapAction
  var normalizedRect: CGRect

  init(id: UUID = UUID(), action: EbookTapAction, normalizedRect: CGRect) {
    self.id = id
    self.action = action
    self.normalizedRect = normalizedRect
  }
}

enum EbookProgressDisplay: String, CaseIterable {
  case percent
  case page
}

private let defaultTapZones: [EbookTapZone] = [
  EbookTapZone(action: .previousPage, normalizedRect: CGRect(x: 0, y: 0, width: 0.25, height: 1)),
  EbookTapZone(action: .nextPage, normalizedRect: CGRect(x: 0.75, y: 0, width: 0.25, height: 1)),
]

class EbookReaderPreferences: ObservableObject {
  @AppStorage("ebookReader.fontSize") var fontSize: Double = 1.0
  @AppStorage("ebookReader.fontWeight") var fontWeight: Double = 1.0
  @AppStorage("ebookReader.textNormalization") var textNormalization: Bool = false
  @AppStorage("ebookReader.fontFamily") var fontFamily: FontFamily = .newsreader
  @AppStorage("ebookReader.theme") var theme: Theme = .auto
  @AppStorage("ebookReader.customBackgroundColor") var customBackgroundColor: SwiftUI.Color = SwiftUI.Color(
    red: 0.23,
    green: 0.18,
    blue: 0.14
  )
  @AppStorage("ebookReader.customTextColor") var customTextColor: SwiftUI.Color = SwiftUI.Color(
    red: 0.94,
    green: 0.89,
    blue: 0.80
  )
  @AppStorage("ebookReader.pageMargins") var pageMargins: PageMargins = .medium
  @AppStorage("ebookReader.columnCount") var columnCount: ColumnCount = .auto
  @AppStorage("ebookReader.showCoverWhenClosed") var showCoverWhenClosed: Bool = false
  @AppStorage("ebookReader.scroll") var scroll: Bool = false
  @AppStorage("ebookReader.tapToNavigate") var tapToNavigate: Bool = true
  @AppStorage("ebookReader.useVolumeButtonsForPageTurn") var useVolumeButtonsForPageTurn: Bool = false
  @AppStorage("ebookReader.autoScrollSpeed") var autoScrollSpeed: Double = 0.0
  @AppStorage("ebookReader.progressDisplay") var progressDisplay: EbookProgressDisplay = .percent
  @AppStorage("ebookReader.showProgressHeader") var showProgressHeader: Bool = true
  @AppStorage("ebookReader.showMiniPlayer") var showMiniPlayer: Bool = true

  @AppStorage("ebookReader.readAlongFollows") var readAlongFollowsNarration: Bool = true
  @AppStorage("ebookReader.readAlongHighlightsWord") var readAlongHighlightsWord: Bool = true
  @AppStorage("ebookReader.readAlongHighlightsSentence") var readAlongHighlightsSentence: Bool = true

  @AppStorage("ebookReader.tapZonesData") private var tapZonesData: Data = Data()

  var tapZones: [EbookTapZone] {
    get {
      guard !tapZonesData.isEmpty,
        let zones = try? JSONDecoder().decode([EbookTapZone].self, from: tapZonesData)
      else { return defaultTapZones }
      return zones
    }
    set {
      tapZonesData = (try? JSONEncoder().encode(newValue)) ?? Data()
    }
  }

  func resetTapZones() {
    tapZonesData = Data()
  }

  @AppStorage("ebookReader.publisherStyles") var publisherStyles: Bool = true
  @AppStorage("ebookReader.lineHeight") var lineHeight: Double = 1.2
  @AppStorage("ebookReader.paragraphIndent") var paragraphIndent: Double = 0.0
  @AppStorage("ebookReader.paragraphSpacing") var paragraphSpacing: Double = 0.0
  @AppStorage("ebookReader.wordSpacing") var wordSpacing: Double = 0.0
  @AppStorage("ebookReader.letterSpacing") var letterSpacing: Double = 0.0
  @AppStorage("ebookReader.textAlign") var textAlign: TextAlign = .original

  enum FontFamily: String, CaseIterable, Identifiable {
    case system = "Original"
    case newsreader = "Newsreader"
    case sansSerif = "Sans Serif"
    case iowanOldStyle = "Iowan Old Style"
    case palatino = "Palatino"
    case athelas = "Athelas"
    case georgia = "Georgia"
    case seravek = "Seravek"
    case helveticaNeue = "Helvetica Neue"
    case arial = "Arial"
    case iaWriterDuospace = "IA Writer Duospace"
    case accessibleDfA = "Accessible DfA"
    case openDyslexic = "OpenDyslexic"

    var id: String { rawValue }

    static let groups: [[FontFamily]] = [
      [.newsreader, .system, .sansSerif],
      [.iaWriterDuospace, .accessibleDfA, .openDyslexic],
      [.iowanOldStyle, .palatino, .athelas, .georgia, .seravek, .helveticaNeue, .arial],
    ]

    var readiumFontFamily: ReadiumNavigator.FontFamily? {
      switch self {
      case .system: return nil
      case .newsreader: return .newsreader
      case .sansSerif: return .sansSerif
      case .iowanOldStyle: return .iowanOldStyle
      case .palatino: return .palatino
      case .athelas: return .athelas
      case .georgia: return .georgia
      case .seravek: return .seravek
      case .helveticaNeue: return .helveticaNeue
      case .arial: return .arial
      case .iaWriterDuospace: return .iaWriterDuospace
      case .accessibleDfA: return .accessibleDfA
      case .openDyslexic: return .openDyslexic
      }
    }
  }

  /// Earmark's reading themes. Auto follows the system: Paper by day, Night by night.
  enum Theme: String, CaseIterable, Identifiable {
    case auto = "Auto"
    case paper = "Paper"
    case sepia = "Sepia"
    case night = "Night"
    case custom = "Custom"

    var id: String { rawValue }
  }

  enum ColumnCount: String, CaseIterable, Identifiable {
    case auto = "Auto"
    case one = "1"
    case two = "2"

    var id: String { rawValue }

    var label: LocalizedStringResource {
      switch self {
      case .auto: "Auto"
      case .one: "1 Column"
      case .two: "2 Columns"
      }
    }

    var readiumColumnCount: ReadiumNavigator.ColumnCount {
      switch self {
      case .auto: .auto
      case .one: .one
      case .two: .two
      }
    }
  }

  enum TextAlign: String, CaseIterable, Identifiable {
    case original = "Original"
    case left = "Left"
    case right = "Right"
    case justify = "Justify"

    var id: String { rawValue }

    var readiumTextAlign: ReadiumNavigator.TextAlignment? {
      switch self {
      case .original: nil
      case .left: .left
      case .right: .right
      case .justify: .justify
      }
    }
  }

  enum PageMargins: String, CaseIterable, Identifiable {
    case narrow = "Narrow"
    case medium = "Medium"
    case wide = "Wide"

    var id: String { rawValue }

    var value: Double {
      switch self {
      case .narrow: return 0.5
      case .medium: return 1.0
      case .wide: return 1.5
      }
    }
  }
}

extension EbookReaderPreferences {
  func toEPUBPreferences(colorScheme: ColorScheme) -> EPUBPreferences {
    var prefs = EPUBPreferences()

    prefs.fontSize = max(0.1, fontSize)
    prefs.fontWeight = fontWeight
    prefs.textNormalization = textNormalization
    prefs.fontFamily = fontFamily.readiumFontFamily
    let scheme = preferredColorScheme ?? colorScheme
    prefs.theme = theme.toReadiumTheme(colorScheme: scheme)
    if let palette = theme.earmarkPalette(colorScheme: scheme) {
      prefs.backgroundColor = ReadiumNavigator.Color(rawValue: palette.background)
      prefs.textColor = ReadiumNavigator.Color(rawValue: palette.text)
    } else {
      prefs.backgroundColor = ReadiumNavigator.Color(uiColor: UIColor(customBackgroundColor))
      prefs.textColor = ReadiumNavigator.Color(uiColor: UIColor(customTextColor))
    }
    prefs.pageMargins = pageMargins.value
    prefs.scroll = scroll
    prefs.columnCount = columnCount.readiumColumnCount

    prefs.publisherStyles = publisherStyles
    if !publisherStyles {
      prefs.lineHeight = lineHeight
      prefs.paragraphIndent = paragraphIndent
      prefs.paragraphSpacing = paragraphSpacing
      prefs.wordSpacing = wordSpacing
      prefs.letterSpacing = letterSpacing
    }

    if let readiumTextAlign = textAlign.readiumTextAlign {
      prefs.publisherStyles = false
      prefs.textAlign = readiumTextAlign
    }

    return prefs
  }

  var preferredColorScheme: ColorScheme? {
    guard theme == .custom else { return theme.colorScheme }

    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    UIColor(customBackgroundColor).getRed(&red, green: &green, blue: &blue, alpha: nil)
    let luminance = 0.299 * red + 0.587 * green + 0.114 * blue
    return luminance < 0.5 ? .dark : .light
  }
}

extension EbookReaderPreferences.Theme {
  var colorScheme: ColorScheme? {
    switch self {
    case .auto, .custom: return nil
    case .paper, .sepia: return .light
    case .night: return .dark
    }
  }

  func toReadiumTheme(colorScheme: ColorScheme) -> ReadiumNavigator.Theme {
    switch self {
    case .auto, .custom: return colorScheme == .dark ? .dark : .light
    case .paper: return .light
    case .night: return .dark
    case .sepia: return .sepia
    }
  }

  /// The theme Auto stands for right now.
  func resolved(colorScheme: ColorScheme) -> Self {
    guard self == .auto else { return self }
    return colorScheme == .dark ? .night : .paper
  }

  /// Earmark's page and text colours (nil for Custom, which uses the person's own).
  func earmarkPalette(colorScheme: ColorScheme) -> (background: Int, text: Int)? {
    switch resolved(colorScheme: colorScheme) {
    case .paper: return (0xFBF8F2, 0x24201C)
    case .sepia: return (0xF3E7D3, 0x3A2E22)
    case .night: return (0x121014, 0xE8E2DA)
    case .auto, .custom: return nil
    }
  }
}

/// Earmark's accents for the Reader's controls and read-along highlight.
enum EarmarkStyle {
  static func accent(_ theme: EbookReaderPreferences.Theme, colorScheme: ColorScheme) -> SwiftUI.Color {
    switch theme.resolved(colorScheme: colorScheme) {
    case .sepia: SwiftUI.Color(red: 0x7A / 255, green: 0x3B / 255, blue: 0x22 / 255)
    case .night: SwiftUI.Color(red: 0xE8 / 255, green: 0xC7 / 255, blue: 0x7A / 255)
    case .custom where colorScheme == .dark: SwiftUI.Color(red: 0xE8 / 255, green: 0xC7 / 255, blue: 0x7A / 255)
    default: SwiftUI.Color(red: 0x6B / 255, green: 0x2F / 255, blue: 0x57 / 255)
    }
  }

  static func onAccent(_ theme: EbookReaderPreferences.Theme, colorScheme: ColorScheme) -> SwiftUI.Color {
    let isNight = theme.resolved(colorScheme: colorScheme) == .night || (theme == .custom && colorScheme == .dark)
    return isNight ? SwiftUI.Color(red: 0x2A / 255, green: 0x14 / 255, blue: 0x24 / 255) : .white
  }

  /// The narrated sentence: a warm amber wash, as in Earmark.
  static let sentenceHighlight = UIColor(red: 201 / 255, green: 138 / 255, blue: 60 / 255, alpha: 1)

  /// Newsreader (SIL Open Font License), bundled with the app.
  static let newsreaderFamily = ReadiumNavigator.FontFamily(rawValue: "Newsreader")

  private static func fontURL(_ name: String) -> URL? {
    Bundle.main.url(forResource: name, withExtension: "ttf")
      ?? Bundle.main.url(forResource: name, withExtension: "ttf", subdirectory: "Fonts")
  }

  /// Makes Newsreader available to SwiftUI too (the reader's "Aa"), once per launch.
  static let registerFonts: Void = {
    for name in ["Newsreader", "Newsreader-Italic"] {
      if let url = fontURL(name) {
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
      }
    }
  }()

  static var fontFamilyDeclarations: [AnyHTMLFontFamilyDeclaration] {
    guard let regular = fontURL("Newsreader").flatMap({ FileURL(url: $0) }) else { return [] }
    var faces = [CSSFontFace(file: regular, style: .normal, weight: .variable(200...800))]
    if let italic = fontURL("Newsreader-Italic").flatMap({ FileURL(url: $0) }) {
      faces.append(CSSFontFace(file: italic, style: .italic, weight: .variable(200...800)))
    }
    return [
      CSSFontFamilyDeclaration(fontFamily: newsreaderFamily, fontFaces: faces)
        .eraseToAnyHTMLFontFamilyDeclaration()
    ]
  }
}

extension ReadiumNavigator.FontFamily {
  static let newsreader = EarmarkStyle.newsreaderFamily
}
