import SwiftUI

/// Asks for the two files on the first launch, then says how the chevron works.
struct SetupView: View {
    let isAllowListReady: Bool
    let isOrderReady: Bool
    let onAllowList: () -> Void
    let onOrder: () -> Void
    let onDone: () -> Void
    let onQuit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if isAllowListReady && isOrderReady {
                Text("You’re set").font(.title3.bold())
                Text("Hold **⌘** and drag icons to the left of the chevron to hide them.\nClick the chevron to show or hide them.\nRight-click it to turn icons on or off.")
                    .foregroundStyle(.secondary).lineSpacing(3)
                HStack {
                    Spacer()
                    Button("Done", action: onDone).buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                }
            } else {
                Text("Allow access to the menu bar settings").font(.title3.bold())
                Text("macOS keeps these in two protected files. Allow each one once. The app only uses them to show and hide icons.")
                    .foregroundStyle(.secondary)
                step("Which icons are on", "To turn icons on and off", isReady: isAllowListReady, action: onAllowList)
                step("The order of the icons", "To know what is left of the chevron", isReady: isOrderReady, action: onOrder)
                Divider()
                Button("Quit", action: onQuit)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(20)
        .frame(width: 440)
    }

    private func step(
        _ title: String, _ detail: String, isReady: Bool, action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 10) {
            Divider()
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                    Text(detail).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                if isReady {
                    Label("Allowed", systemImage: "checkmark").foregroundStyle(.green)
                } else {
                    Button("Allow…", action: action).buttonStyle(.borderedProminent)
                }
            }
        }
    }
}
