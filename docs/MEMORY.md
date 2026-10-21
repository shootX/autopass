# Autopass memory

## 2026-10-21 — Phase 1

Tokens and base components only. Home, QR, and the other screens still use their old layout.

### Decisions
- Color sets use the DESIGN.md §1 names. `Theme.navy = Color("Navy")` and the same pattern for the rest. `AccentColor` is `#133A6B`.
- `forest` and `lime` are removed. `foam`, `field`, `line`, and `panelMuted` alias `background`, `fieldFill`, `hairline`, and `onNavyMuted` so unmigrated screens still compile.
- Fills that were lime behind dark text are `sageTint` (ink on sage is about 14:1). Primary CTAs that were ink-on-lime are white on navy. Wash marks on the dark cards are white. Auth links and the scanner stroke use `mint` (about 10:1 on ink).
- App icon is a square 1024 navy field, opaque, no pre-rounded corners. The symbol is the on-navy treatment (white arc, track `#3E6B8F`). The primary symbol's navy stroke would disappear on navy.
- Logo image sets: `AutopassLockup`, `AutopassLockupOnNavy`, `AutopassSymbol` (SVG, preserve vector data). `MarkView` is gone.
- `FloatingTabBar` is a `safeAreaInset` on `MainView`: 36 pt gap + 72 pt bar + 28 pt above the home indicator. Client tabs: მთავარი, რუკა, QR, მაღაზია, პროფილი. Manager: ჯავშნები, სკანერი, პროფილი.
- `QRButton` title is „QR კოდის ჩვენება“. `Copy.showQR` is still „QR კოდი“ for existing screen titles. The tab label is „QR“.
- Booking stays unwired. No new entry point and no booking API calls.
- `geocar.ge` remains only as the checkout return host inside `CheckoutController`. It is not shown as the product name.

### Open questions
- The app has no booking control today. „Visible but disabled“ still needs a call: a disabled shortcut on Home in phase 2, or stay out of navigation as TASKS §8 says.
- Splash is still light, with the primary lockup. The navy launch screen is phase 2.
- A few old labels are still 12 pt (shop coin caption, home end date). New components are 13 pt or larger.
- Xcode warns that the asset name `Mint` collides with SwiftUI `Color.mint`. The name stays so it matches the spec. Call sites use `Theme.mint`.

## 2026-10-21 — Phase 2

Home, QR, splash, and the package detail screen. Branch `phase-2-design`. Not pushed.

### Decisions
- `PlanKind` lives in `PackagePlan.swift`, not in `WashPass`. `PackagePlan(pass:)` is always `.count`. Unlimited, discount, monthly savings, and wash history are preview fixtures. TODO marks the missing API fields.
- Splash follows the phase 2 request: primary lockup, centered, on `Theme.background`, fade-in 0.7s. `splash.png` and DESIGN §7 still show a navy launch screen.
- Home bookings tile is on screen and disabled. It does not navigate and does not call `book`.
- Counts use „დარჩენილია N რეცხვა“ and „M-დან“. No `N/M` on Home, QR, or the package detail. The manager result row still has the old form; that screen is phase 3.
- Package detail renew toggle only changes local state. There is no API to persist `renewal`.

### Open questions
- Should splash match `splash.png` (navy, on-navy lockup) instead of the white fade-in?
- Wash history, monthly savings, and the unlimited flag are not in the payload. Which response should feed them later?
- The bookings tile is visible but dead. Remove it until the feature exists, or keep it disabled?
- Nearest branch is the first item from `branches`, not a distance sort. Is that order already “nearest”?
