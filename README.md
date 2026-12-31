# menubar-chevron

Hides the menu bar icons you don't need behind a chevron, on macOS 27. Click the chevron to see them,
click it again to hide them.

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/list-dark.png"><img src="docs/list-light.png" alt="The menu bar with the hidden icons away and showing, and the list where each icon is Shown, Hidden or Off" width="470"></picture>

<sub>Illustration with made-up apps.</sub>

## Install

Needs macOS 27 and the Swift command line tools.

```sh
make install    # builds, copies to ~/Applications and starts it
```

On the first launch it asks for two files that macOS protects: the list of icons that are on, and their
order. Click **Allow…** for each and confirm the file that's already selected. The app gets access to
these two files and nothing else, and needs no Accessibility or Screen Recording permission.

`make uninstall` quits and removes it. Turn off **Start at Login** first.

## Use

- **Hide an icon:** hold ⌘ and drag it to the left of the chevron. Drag it back to the right to keep it
  shown. You can also drag the chevron.
- **See the hidden icons:** click the chevron. They stay until you click it again.
- **Choose from a list:** right-click the chevron. Each icon is **Shown**, **Hidden** (behind the chevron)
  or **Off**, which keeps it away even while the hidden icons show.

**Start at Login** and **Quit** are at the bottom of the list. Quitting brings back every icon the app hid
or turned off, and the next launch hides them again.

## Good to know

- macOS turns icons on and off per app, so all icons of one app go together.
- The icon of a new app starts hidden, because macOS puts new icons at the far left.
- The clock and Control Center can't be turned off. Siri's icon isn't in the list, because macOS ignores
  its setting.
- **When in use** marks an icon that macOS only shows while it's needed, such as Screen Mirroring. Choose
  **Shown** to keep it in the menu bar.
- After a crash the hidden icons stay hidden until you open the app again. You can also turn them on in
  System Settings, under Menu Bar.
- If icons stop reacting, `killall MenuBarAgent` restarts the menu bar. macOS starts it again right away.

## How it works

macOS 27 draws the whole menu bar in one process, so the old trick of pushing icons off the screen no
longer works. This app uses the switches of macOS itself, the ones in System Settings under Menu Bar.
Apple doesn't document how they are stored, so an update of macOS can break it.

- `IconManager` decides which icons are on. It remembers what it turned off, to put it back.
- `Positions` tells what is left of the chevron, and moves icons across it.
- `SystemMenuBar` reads and changes the menu bar settings, with `AllowList` for apps and `BuiltInItem` for
  the icons of macOS. `ProtectedFile` handles access to the two files.
- `Chevron` is the menu bar item. `IconList` is its list and `SetupView` the first launch.

`make test` runs the tests. `make icon` remakes the app icon from `Icon/AppIcon.svg`.

The app isn't signed with an Apple developer certificate. Its signature only holds its ID, so that macOS
keeps your choice for the two files after an update. The downside is that another app on your Mac could
use the same ID to reach these two files.

## License

[MIT](LICENSE)
