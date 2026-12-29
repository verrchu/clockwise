import SwiftUI

struct SettingsView: View {
    static let launchKey = "openMainWindowOnLaunch"

    @AppStorage(Self.launchKey) private var openOnLaunch = true
    @AppStorage(WidgetBreaks.key) private var offerBreaks = true

    var body: some View {
        GroupBox {
            VStack(spacing: 12) {
                setting(
                    "Open main window on launch", symbol: "macwindow",
                    detail: "You can always open it from the Dock.", isOn: $openOnLaunch)
                Divider()
                setting(
                    "Offer breaks on pause", symbol: "cup.and.saucer",
                    detail: "Turn off to pause in one click.", isOn: $offerBreaks)
            }
            .toggleStyle(.switch)
            .padding(10)
        }
        .padding(18)
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func setting(_ title: String, symbol: String, detail: String, isOn: Binding<Bool>)
        -> some View
    {
        Toggle(isOn: isOn) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .frame(width: 22)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).fontWeight(.medium)
                    Text(detail).font(.callout).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        }
    }
}

final class SettingsWindow: NSWindow {
    init() {
        let view = NSHostingView(rootView: SettingsView())
        super.init(
            contentRect: NSRect(origin: .zero, size: view.fittingSize),
            styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "Settings"
        isReleasedWhenClosed = false
        isRestorable = false
        collectionBehavior = [.moveToActiveSpace]
        appearance = NSAppearance(named: .darkAqua)
        contentView = view
        center()
    }
}
