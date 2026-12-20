# OS Experience for iOS 6 · Port 2

Experimental armv7 build for jailbroken iPads. Requires Cydia Substrate and PreferenceLoader. Settings are in Russian.

**New in Port 2** — the desktop Dock hides automatically. Swipe up with one finger from the bottom edge to reveal it for three seconds. Launchpad and Mission Control keep the Dock visible. Turn off **Автоматически скрывать Dock** in Settings → OS Experience to restore the previous behavior.

This independent port combines the iOS 6 engine from 0.8.0 with selected 1.0.7 features, including snapping, transition speed and thumbnail selection. Preview updates use periodic snapshots. The iOS 7 tutorial and Activator actions are omitted.

**Verification** — installed on iPad3,1 running iOS 6.1.3. The Preferences controller loaded 15 rows and all configured selectors resolved. SpringBoard and backboardd stayed running during the post-install checks. Dock policy tests passed on macOS. Touch behavior and compatibility with other devices have not been fully verified.

**Installation** — save your work and keep SSH available. Remove any previous OS Experience package first. Install the attached .deb as root, then restart the interface with `launchctl stop com.apple.backboardd`. To recover over SSH, run `dpkg -r com.eswick.osexperience && launchctl stop com.apple.backboardd`.

**Пользователям iOS 6** — для вызова Dock проведите одним пальцем от нижнего края рабочего стола вверх. Панель скроется через три секунды. Настройки доступны в разделе «Настройки → OS Experience». Перед установкой удалите прежнюю версию и сохраните её пакет для отката.

Package version `1.0.7~ios6port2` · SHA-256

```
42164bb82d1590eacf44baad6ded87ae0072d3f952b3e4011f1f10bb99662d97  OSExperience-1.0.7-ios6-port2.deb
```

Original work by Evan Swick. See NOTICES.txt for license and third-party credits.
