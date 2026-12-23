# Dashboard Application Viewer

[简体中文](README_zh.md) · [English](README.en.md) · [Français](README.fr.md)

Dashboard Application Viewer is the native client for `harmony_get_market`. It queries public SDK, version, category, and rating information through the back end's `/api/v0` endpoints while retaining the ArkWeb entry to the S Site.

- Bundle name: `top.rayawa.dashboard`
- Version: `3.3.0`
- Build number: `30300001`
- Target: `26.0.0` (HarmonyOS 7 / API 26); minimum compatible version: `6.0.0(20)` (API 20)
- Devices: phone, tablet, and 2in1
- Current development branch: `v3.0.0(20)`

## Interface

The root page uses `HdsNavigation`, child pages use `HdsNavDestination`, and five main pages are connected by fixed-title `HdsTabs`. The bottom bar no longer auto-hides or uses its previous layout:

1. **Home** — shows that the total equals applications plus Atomic Services; wide layouts place totals, service status, and recently listed apps side by side.
2. **Favorites** — switches between applications and developers; swipe to remove a favorite or long-press for selection, batch removal, and drag sorting. Pinch to switch between two, three, and four columns.
3. **Discovery** — browse featured apps, rankings, topics, invitation tests, and developer lists.
4. **App Details** — places search and an overview/list switcher at the top. The list supports type and field filters, sorting, and pagination.
5. **My** — shows the app icon and names, settings, additional links, version, copyright, and ICP filing information. The tutorial is intentionally available here only, rather than duplicated in the title bar; Contact Us opens as a dismissible half-modal sheet.

The app list, search results, deep links, and system-share entry all use the same native detail template:

```text
Locate app → load API data with a loading state → inject data → render the native detail template
```

The detail page contains an app summary, compact tag-and-text metadata, screenshots, download and rating trends, description, and release notes. Charts support point selection, pinch-to-zoom, and one-finger panning. Sharing from this page creates an S Site detail card with the app icon.

Cross-device continuation saves the selected main tab, App Details subview, native detail target, and scroll position. The target device restores `pages/Dashboard` before navigating back to the corresponding tab or detail location. Only version 3.0.0 or later accepts the current continuation format.

Developer lists support pull-to-refresh, search within the developer’s apps, and page jumps. S Site is available under My → Friend Links.

Version 3.3.0 adds a dedicated Discovery tab, live Home sync updates with auto-reconnect, cumulative rating rankings, topic submissions, invitation-test browsing and link submission, rebuilt 28-field advanced filters, a collection management page, and password-protected Developer Options.

## Data, cache, and weak-network behavior

All native data pages use `services/api/MarketApi.ets`; pages do not construct HTTP requests directly. Every API request includes the same app User-Agent.

- Home data is fresh for 5 minutes, list data for 2 minutes, and detail/chart data for 30 minutes.
- A valid cache entry is read directly from local storage to reduce startup and navigation delays.
- After expiry, the app requests the network; on failure, it can fall back to cached data up to 30 days old.
- Pages clearly mark offline cache data and display its timestamp.
- Submission requests are never cached, and background updates for existing apps bypass fresh cache entries.
- Clear Cache removes API cache files, ArkWeb storage, and cookies while retaining the username and settings.
- The current API cache size is displayed beside Clear Cache under My → Settings.

In 3.1.1, download counts, app counts, byte sizes, and chart counts show their original values. The daily maximum downloads list keeps the latest record for each app.

In 3.2.0, chart axes use compact units, dates use two lines, and legends adapt to their available width. Download details and application fields retain exact values; percentages use up to two decimals, with tiny nonzero shares shown as less than 0.01%.

## Error handling and logging

- File, window, network, prompt, share-session, and optional-device-capability calls provide exception or rejection fallbacks.
- Toast messages are routed through `ui/feedback/safeUi.ets`; a temporarily unavailable UI context is logged without interrupting the main flow.
- Console messages use the `[Dashboard][module path][level]` prefix for easier filtering.
- Smart Holding checks `SystemCapability.MultimodalAwareness.Motion` before use and restores the standard button layout on unsupported devices.
- The default system-share thumbnail and vibration-effect capability results are reused after first use, avoiding repeated resource reads and capability queries within a session.

## Settings and device capabilities

My → Settings persists the username, vibration intensity, light-field effect, and immersive material level. At startup, values are hydrated from Preferences into `AppStorage`; later reads use the in-process cache while writes remain persistent.

- The username is included with submission requests; when left blank, the device name is used.
- Vibration offers Off, Dynamic, and Strong levels. The control is hidden on devices without vibration hardware.
- Press lighting retains the Dim and Bright levels. A previously saved High-Brightness level falls back to Bright.
- The app declares network, network-status, gesture-detection, and vibration permissions. Optional capabilities have fallback behavior when unavailable.

## Responsive layout and accessibility

Pages use shared window-width breakpoints:

- Small: `< 600vp`
- Medium: `600vp–839vp`
- Large: `≥ 840vp`

Cards, charts, and detail fields adjust their columns with `GridRow/GridCol`; the app list remains horizontally scrollable on narrow screens. Interactive controls, charts, images, states, and primary content provide Chinese `accessibilityText` labels.

Theme colors are maintained in:

- `entry/src/main/resources/base/element/color.json`
- `entry/src/main/resources/dark/element/color.json`

All `v3_*` colors provide light and dark variants. The S Site ArkWeb placeholder uses `#EEF6FE` in light mode and `#030712` in dark mode.

## Key directories

```text
entry/src/main/ets/
├── abilities/
├── pages/
│   ├── Dashboard.ets
│   ├── main/          HomePage, CollectionPage, DiscoveryPage, AppsPage, MyPage
│   ├── collection/
│   ├── search/
│   ├── detail/
│   ├── discovery/
│   ├── settings/
│   ├── web/
│   └── startup/
├── components/        common, apps, charts, collection, detail, discovery, home, ...
├── models/
├── domain/            apps, charts, collection, discovery, rankings, sdk, search
├── services/          api, cache, discovery, sharing, storage, telemetry
├── state/
├── config/
├── ui/                animation, charts, feedback, icons, interaction, navigation, theme
└── utils/             device, diagnostics, format, links, runtime, url, web

docs/                  architecture, i18n
scripts/               build and verification tools
```

See [ARCHITECTURE.md](../architecture/overview.md) for module boundaries, state rules, lifecycle, and resource ownership.

## Main API endpoints

- `GET /api/v0/market_info`
- `GET /api/v0/apps/list/{page}`
- `GET /api/v0/apps/app_id/{app_id}`
- `GET /api/v0/apps/pkg_name/{pkg_name}`
- `GET /api/v0/apps/metrics/{pkg_name}`
- `GET /api/v0/rankings/rate_history?pkg_name={pkg_name}`
- `GET /api/v0/charts/rating`
- `GET /api/v0/charts/min_sdk`
- `GET /api/v0/charts/target_sdk`
- `GET /api/v0/charts/api_history`
- `POST /api/v0/submit`

The back end's runtime routes are authoritative. See `API.md`, `API_DOCS.md`, and `/openapi.json` in the `harmony_get_market` repository for the complete reference.

## Development and verification

1. Open the project with a DevEco Studio release that supports HarmonyOS SDK 26.0.0.
2. Install HarmonyOS SDK 26.0.0 and keep the minimum compatible version at API 20.
3. Configure a valid local signing profile; absolute paths from another developer's machine cannot be reused directly.
4. Build and test phone, tablet, or 2in1 targets on a device or emulator.
5. Verify weak-network fallback, cache clearing, light/dark themes, 600/840vp breakpoints, the single inbound share entry, sharing from app details and friend links, continuation position, table scrolling/page jumps, and screen-reader output.
6. On devices with and without vibration hardware, verify settings visibility and fallback behavior.

## Privacy and notices

Market data is collected from the internet and is provided for reference only; its accuracy, completeness, and authenticity are not guaranteed. The app uses device information to construct its request User-Agent and anonymous runtime telemetry. A username explicitly set by the user is sent with submission requests. Refer to the in-app privacy policy for details.

Copyright © 2026 Project maintainers. All rights reserved. Filing domain: `rayawa.top`; ICP filing: 京ICP备2025153453号.
