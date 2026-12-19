# The app runs natively on iPad with the Depot-App's layout: the iPad decides the window, the tabs sit on top, no sidebar

Status: accepted 2026-12-19 by the Main Operator: "yes, accept ADR 0005, use \"dieses Geräts\"" (the second part changes the Widget-Zugang copy "dieses iPhones" to "dieses Geräts"). They had asked on 2026-12-19 for every Hotwire Native iOS app of theirs to use the iPad layout of the Depot-App ("All ios apps in the CC using hotwire native should replicate the ipad layout configuration from the Depot iOS App") and answered the one question this raises, reversing "iPhone only", with "this will be iPad too". It supersedes ADR 0002's bullet "iPhone only, so the bottom bar; no sidebar" and the Specification's default for open question 5. The rest of ADR 0002 to 0004 stands. Source: depot-ios ADRs 0005 to 0010.

The app and the widget were iPhone-only (`TARGETED_DEVICE_FAMILY 1`), so on an iPad they ran as a phone-sized window. Compared with the Depot-App:

| The Depot-App | The Rechnungen-App | |
|---|---|---|
| App and widget `1,2` | was `1` | adopted |
| All four orientations on iPad, iPhone as before; no `UIRequiresFullScreen`, no `sizeRestrictions` | portrait only | adopted (`UISupportedInterfaceOrientations~ipad`) |
| Own `UITabBarController` with `UITab` | the same (ADR 0004) | matches |
| `mode = .tabBar`: bottom on iPhone, top on iPad, no sidebar | not set, so iPad would show a sidebar | adopted |
| One Navigator per tab | the same (ADR 0002) | matches |
| `navigationItem.style = .editor` on iPad, so the page's title moves to the leading edge | none | adopted (`PageViewController`) |
| A dot replaces the badge on the top bar, which draws no badges | the app has no badge | not needed |
| Status tab, Menü-Sheet | none | exception: Depot-only (ADR 0004: no fixed last tab) |
| Medium Positionen-Widget only on iPad | small, medium, Lock Screen | adopted: no small on iPad |

- **The iPad decides its window size.** The app can't force fullscreen: on iPadOS 26 and later the iPad's own setting (Settings › Multitasking & Gestures) decides, and a windowed app keeps the size the Main Operator gave it. The app sets neither `UIRequiresFullScreen` nor a minimum window size and supports resizable windows (depot-ios ADR 0005). The web pages lay out to any width.
- **The tab bar** is at the bottom on iPhone and at the top on iPad, never a sidebar (`mode = .tabBar`). The iPad's top bar draws no tab images; the titles carry it. The bar still stays on pushed pages and the selected tab's second tap still pops or scrolls (ADR 0002, NT-2).
- **Sheets are the system's.** Safari, the Basic Auth sheet and Widget-Zugang use the default sheet styles, which iPad shows as centred panels. The file preview (a bare `QLPreviewController`, `App/FilePreview.swift`) opens full screen on iPad, as in the Depot-App (seen on the simulator, invoice RE-202611-01 › "PDF öffnen"); nothing in the app sets a style.
- **The widget** drops `systemSmall` on iPad (about 135 pt wide there, too narrow for the figures, depot-ios QA); medium and the Lock Screen widget stay.
- **Still one scene.** `UIApplicationSupportsMultipleScenes` stays `false`.

Rejected:
- **A sidebar** (`.sidebarAdaptable`): the Main Operator chose a top bar in the Depot-App; the four tabs need no sidebar.
- **Fullscreen forced by the app** (`UIRequiresFullScreen`): it leaves a windowed iPad at its remembered size (depot-ios ADR 0005, checked there on the simulator).
