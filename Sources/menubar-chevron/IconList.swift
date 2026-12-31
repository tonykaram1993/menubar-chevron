import SwiftUI

/// The list that opens with a right-click: every icon with its place, Start at Login and Quit.
struct IconList: View {
    let items: [MenuBarItem]
    let place: (MenuBarItem) -> IconManager.Place
    let icon: (MenuBarItem) -> NSImage?
    let onChoose: (MenuBarItem, IconManager.Place) -> Void
    let startsAtLogin: Bool
    let onStartAtLogin: @MainActor @Sendable (Bool) -> Void
    let onQuit: () -> Void
    var maxHeight: CGFloat = 480

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 7) {
                    section("Built-in", items.filter { $0.group == .builtIn })
                    fixed("Control Center", symbol: "switch.2")
                    fixed("Clock", symbol: "clock")
                    section("Apps", items.filter { $0.group == .app }).padding(.top, 8)
                }
                .padding(14)
            }
            .frame(maxHeight: maxHeight)
            .fixedSize(horizontal: false, vertical: true)
            Divider()
            VStack(spacing: 8) {
                HStack {
                    Text("Start at Login")
                    Spacer()
                    Toggle(
                        "Start at Login", isOn: Binding(get: { startsAtLogin }, set: onStartAtLogin)
                    )
                    .toggleStyle(.switch).controlSize(.mini).labelsHidden()
                }
                HStack {
                    Button("Quit", action: onQuit).buttonStyle(.plain).keyboardShortcut("q")
                    Spacer()
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
        }
        .frame(width: 390)
    }

    private func section(_ title: String, _ items: [MenuBarItem]) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(items) { row($0) }
        }
    }

    private func row(_ item: MenuBarItem) -> some View {
        HStack(spacing: 8) {
            Group {
                if let icon = icon(item) { Image(nsImage: icon).resizable().scaledToFit() }
            }
            .frame(width: 18, height: 18)
            Text(item.name).lineLimit(1).truncationMode(.tail).help(item.name)
            if item.isOnlyWhenActive, place(item) == .shown {
                Text("when in use").font(.caption).foregroundStyle(.secondary).fixedSize()
                    .help("macOS shows it only while it's in use. Choose Shown to keep it in the menu bar.")
            }
            Spacer(minLength: 8)
            PlacePicker(name: item.name, place: place(item)) { onChoose(item, $0) }.fixedSize()
        }
    }

    private func fixed(_ name: String, symbol: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).frame(width: 18, height: 18)
            Text(name)
            Spacer()
            Text("always shown").font(.caption).foregroundStyle(.secondary)
        }
        .frame(height: 22)
    }
}

/// Shown, Hidden or Off. A segmented control wouldn't tell when the chosen one is clicked again.
private struct PlacePicker: View {
    let name: String
    let place: IconManager.Place
    let onChoose: (IconManager.Place) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(IconManager.Place.allCases, id: \.self) { choice in
                Button { onChoose(choice) } label: {
                    Text(choice.rawValue)
                        .font(.system(size: 11))
                        .padding(.horizontal, 8).frame(height: 18)
                        .foregroundStyle(choice == place ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                        .background(
                            choice == place ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear),
                            in: .rect(cornerRadius: 5))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(name): \(choice.rawValue)")
                .accessibilityAddTraits(choice == place ? .isSelected : [])
            }
        }
        .padding(2)
        .background(.quaternary, in: .rect(cornerRadius: 7))
    }
}
