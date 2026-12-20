# OS Experience for iOS 6

[Русская инструкция](README.ru.md) · [Port 2 release notes](RELEASE.md) · [Build instructions](BUILD.txt)

Run several apps in movable windows on a jailbroken iPad. Group windows on separate desktops, switch between them with four fingers, and swipe up from the bottom edge to bring back the Dock.

**Port 2 is experimental.** It uses the [0.8.0 engine](https://github.com/eswick/osexperience/tree/660adbf) and selected features from [Evan Swick’s OS Experience 1.0.7](https://github.com/eswick/osexperience/tree/45d32b7). The settings pane is in Russian. The original iOS 7 tutorial, Activator actions and real-time app mirroring are not included.

| Target | Details |
| --- | --- |
| Device tested | iPad 3 Wi-Fi (iPad3,1), iOS 6.1.3 |
| Binary | armv7, iPhoneOS 6.1 SDK |
| Dependencies | Cydia Substrate and PreferenceLoader |
| Package | `com.eswick.osexperience` · `1.0.7~ios6port2` |

## Install and recover

Download **OSExperience-1.0.7-ios6-port2.deb** from the Port 2 prerelease. Check it against `SHA256SUMS` with `shasum -a 256 -c SHA256SUMS` on macOS. Keep the previous package and a working SSH connection available. This tweak modifies SpringBoard, backboardd and UIKit apps. Save your work before restarting the interface.

The port shares the upstream package ID. Remove an existing OS Experience installation first. Copy the downloaded file to the iPad and run these commands as root in that directory. Only restart the interface after installation succeeds.

```sh
dpkg -i OSExperience-1.0.7-ios6-port2.deb && launchctl stop com.apple.backboardd
```

If the interface crashes repeatedly, remove the tweak over SSH.

```sh
dpkg -r com.eswick.osexperience && launchctl stop com.apple.backboardd
```

## First window

Open an app, swipe down with four fingers and tap the arrows on the right of the title bar. Drag the title bar to move the window. In landscape, drag it to either side to snap it to half the screen.

| Gesture | Result |
| --- | --- |
| Swipe up from the desktop’s bottom edge with one finger | Reveal the Dock for three seconds |
| Swipe left or right with four fingers | Switch spaces |
| Swipe up with four fingers | Hide an open title bar or enter Mission Control |
| Swipe down with four fingers | Leave Mission Control or show the full-screen title bar |
| Pinch five fingers together or spread them | Show or dismiss Launchpad |
| Drag, hold or tap the arrows on a window | Resize, rotate or maximize |
| Tap × | Terminate the app. Save changes first. |

In Mission Control, tap **+** to add a desktop, drag a window onto another desktop thumbnail to move it, or tap a thumbnail to switch. The last desktop cannot be removed.

## Preferences and tests

In **Settings → OS Experience**, change Dock behavior, snapping, transition duration and thumbnail updates. Optional previews take one snapshot per second of full-screen apps during Mission Control. They are off by default.

Build with `bash build.sh` from a clean checkout. The script uses the source list in the historical Makefile. To test the Dock state transitions and swipe thresholds on macOS, run the following commands.

```sh
clang test-dock.c -o /tmp/ose-dock-test
/tmp/ose-dock-test
```

## Credits

Original project by [Evan Swick](https://github.com/eswick/osexperience), released under the [MIT license](LICENSE). This is an independent community port. See [third-party notices](NOTICES.txt).
