import SwiftUI

/// Settings › Ebooks: where the Helper is, for Ebook Get. Until both fields are set, the
/// "Get ebook" and "Find ebook" buttons stay hidden.
struct EbookPreferencesView: View {
  @Environment(\.appTheme) var theme

  @State private var service = EbookGet.shared
  @State private var testState: TestState = .idle

  enum TestState: Equatable {
    case idle
    case testing
    case ok
    case failed(String)
  }

  var body: some View {
    Form {
      Section {
        TextField("https://helper.example.ts.net:1235", text: $service.helperURL)
          .textContentType(.URL)
          .keyboardType(.URL)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .accessibilityLabel("Helper address")
          .listRowBackground(theme.colors.background.card)

        SecureField("Helper key", text: $service.helperKey)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .listRowBackground(theme.colors.background.card)
      } header: {
        Text("Helper")
      } footer: {
        Text(
          "The Helper finds ebooks and fetches them into Audiobookshelf. A book that matches one of your audiobooks joins it, so you can read along; others go to the Ebooks library. Your phone needs to reach the Helper, for example over Tailscale. The key is kept in the Keychain."
        )
        .font(.caption)
      }

      Section {
        Button {
          Task { await test() }
        } label: {
          HStack {
            Text("Test Connection")
            Spacer()
            switch testState {
            case .idle:
              EmptyView()
            case .testing:
              ProgressView()
            case .ok:
              Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .accessibilityLabel("Connected")
            case .failed:
              Image(systemName: "xmark.octagon.fill")
                .foregroundStyle(.red)
                .accessibilityLabel("Failed")
            }
          }
        }
        .disabled(!service.isConfigured || testState == .testing)
        .listRowBackground(theme.colors.background.card)
      } footer: {
        if case .failed(let message) = testState {
          Text(message)
            .font(.caption)
            .foregroundStyle(.red)
        }
      }
    }
    .scrollContentBackground(.hidden)
    .background(theme.colors.background.page.ignoresSafeArea())
    .navigationTitle("Ebooks")
    .onChange(of: service.helperURL) { testState = .idle }
    .onChange(of: service.helperKey) { testState = .idle }
  }

  private func test() async {
    testState = .testing
    do {
      try await service.testConnection()
      testState = .ok
    } catch {
      testState = .failed(error.localizedDescription)
    }
  }
}

#Preview {
  NavigationStack {
    EbookPreferencesView()
  }
}
