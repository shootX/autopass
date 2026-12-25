# Autopass — iOS design spec (v5)

Target: SwiftUI app `Autopass` (repo `shootX/GeocarAPP`, folder `Autopass/`). Product name everywhere: **Autopass** (wordmark lowercase `autopass`).
Design source: logo in `docs/design/logo/`. The screen mockups were removed on 2026-12-25 (git history keeps them); the shipped SwiftUI screens are the reference now.
Scope: **UI only** — no API/backend/model changes. Booking screens are designed but the feature stays **disabled** (see §8).
All UI copy is Georgian; reuse/extend `Copy.swift`.

---
## 1. Color tokens
Add as Color Sets in `Autopass/Assets.xcassets/Colors/` (Any appearance; dark mode out of scope for v1 → light only, `.preferredColorScheme(.light)` stays as today). Expose via `Theme.swift` (`Theme.navy = Color("Navy")` …) replacing the current forest/lime palette.

| Token (CSS) | Hex | Color asset | Use |
|---|---|---|---|
| --bg | #FFFFFF | `Background` | screen background |
| --card | #FFFFFF | `Surface` | cards, lists, tab bar |
| --ink | #0B1626 | `Ink` | primary text, icons |
| --ink2 | #26324A | `Ink2` | secondary strong text, row icons |
| --mute | #45505F | `Muted` | helper text, addresses, captions (≥7:1 on white) |
| --line / hairline | #EEF1F4 | `Hairline` | 1 pt card outline, row dividers |
| field fill | #F8FAFB | `FieldFill` | text-field background (stroke #E4E8EE `FieldStroke`) |
| --acc | #133A6B | `Navy` (= AccentColor) | primary buttons, active tab, ring, links |
| --acc-d | #0B2545 | `NavyDeep` | hero gradient end, text on mint |
| --acc-t | #DCEBE4 | `SageTint` | chips/badges on navy, accent tags |
| mint track | #9CCBB8 | `Mint` | logo progress track, hero glow (30 % / 22 % opacity) |
| --champ | #B89B6A | `Champagne` | points star only (decorative, never text) |
| --ok / --ok-t | #2F7A66 / #EAF5F0 | `Success` / `SuccessTint` | open hours, savings, confirmed |
| --warn / --warn-t | #8A5300 / #F8EDD6 | `Warning` / `WarningTint` | pending |
| --bad / --bad-t | #A8322A / #FAE8E4 | `Danger` / `DangerTint` | expired, errors, delete |
| on-navy muted | #C3D2E3 | `OnNavyMuted` | secondary text inside navy hero |
| ring track (light) | #DDE5E1 | `RingTrack` | unused wash segments on white |
Hero gradient: `LinearGradient([#17457E, #0B2545], startPoint: .topLeading, endPoint: .bottomTrailing)` + `RadialGradient(Mint.opacity(0.30) → clear)` from top-leading corner. Set `AccentColor.colorset` = #133A6B.

Contrast: every text/background pair in the mockups was audited ≥ WCAG AA 4.5:1 (≥3:1 for ≥24 pt / ≥18.66 pt bold); minimum text size 13 pt.

## 2. Typography
Mockups use Inter (Latin/numbers) + Noto Sans Georgian. On iOS use the **system font** (SF Pro for Latin/digits; iOS falls back to its Georgian system face automatically) — no custom font needed. Use Dynamic Type styles so text scales; sizes below are the default (Large) size.

| Role | Mockup | SwiftUI | Weight |
|---|---|---|---|
| Display number (wash count, savings, days) | 34–44 pt | `.system(size: 34, weight: .bold, design: .default)` `.monospacedDigit()`, scale with `@ScaledMetric` | bold, tracking −0.5 |
| Large title (h1) | 32 pt | `.largeTitle` (34) → use `.system(.largeTitle).weight(.bold)` | bold, tracking −0.6 |
| Hero headline („დარჩენილია 6 რეცხვა") | 20–22 pt | `.title3.bold()` | bold |
| Section header (h2) | 20 pt | `.title3.weight(.bold)` + trailing hairline | bold |
| Body / row title | 16–17 pt | `.body.weight(.semibold)` | semibold |
| Secondary / helper | 15 pt | `.subheadline` + `Muted` | regular/medium |
| Badge, tab label, caption | 13 pt | `.footnote.weight(.semibold)` | semibold/bold |
| Plate text | 14 pt | `.system(size:14, weight:.bold, design:.monospaced)` tracking 1.5 | bold |
Never go below 13 pt (`.footnote`); avoid `.caption2`.

## 3. Spacing, radius, layout
- Screen padding 20 pt horizontal; status-bar safe area respected; content bottom inset 136 pt on tab screens (for floating tab bar).
- Spacing scale: 4 · 6 · 8 · 10 · 12 · 14 · 16 · 18 · 22 · 28 pt. Card-to-card 12–16; section top 30, header→content 12.
- Radius: card 20 · list group 18 · option card 18 · field 14 · photo 18 · chip 20 (capsule) · button 28 (capsule, h 56) · tab bar 36 (h 72) · active tab 30 · tag 14 (capsule, h 28) · plate 6 · app icon = iOS mask.
- Row min height 64 pt; tap targets ≥ 44 pt.

## 4. Elevation (shadow tokens)
CSS blur ≈ 2 × SwiftUI `radius`. Apply via `ViewModifier`s in `Components.swift`.
| Token | CSS | SwiftUI |
|---|---|---|
| hairline `sh-0` | `0 0 0 1px #EEF1F4` | `.overlay(RoundedRectangle(cornerRadius: r).strokeBorder(Color("Hairline"), lineWidth: 1))` |
| `sh-1` card | `0 1px 2px rgba(11,22,38,.05), 0 6px 20px rgba(11,22,38,.06)` | `.shadow(color: Ink.opacity(0.05), radius: 1, y: 1).shadow(color: Ink.opacity(0.06), radius: 10, y: 6)` |
| `sh-2` floating | `0 2px 4px rgba(11,22,38,.06), 0 12px 28px rgba(11,22,38,.12)` | `.shadow(color: Ink.opacity(0.06), radius: 2, y: 2).shadow(color: Ink.opacity(0.12), radius: 14, y: 12)` |
Rules: cards / lists / option cards / chips = hairline + sh-1. Primary buttons, floating tab bar, navy hero card = sh-2. Text/ghost buttons: no shadow (ghost: 1.5 pt stroke #D5DBE2).
```swift
extension View {
  func card(_ r: CGFloat = 20) -> some View { background(RoundedRectangle(cornerRadius: r).fill(Color("Surface")))
    .overlay(RoundedRectangle(cornerRadius: r).strokeBorder(Color("Hairline"), lineWidth: 1))
    .shadow(color: Color("Ink").opacity(0.05), radius: 1, y: 1).shadow(color: Color("Ink").opacity(0.06), radius: 10, y: 6) }
  func floating() -> some View { shadow(color: Color("Ink").opacity(0.06), radius: 2, y: 2).shadow(color: Color("Ink").opacity(0.12), radius: 14, y: 12) }
}
```

## 5. Components
- **WashesCard (count)** — navy hero card (padding 22, radius 20, sh-2). Header row: „დარჩენილია N რეცხვა" (title3 bold, white) + „M-დან" (Muted-on-navy). Body: segmented ring 124 pt, stroke 12, M segments with 6 pt gaps, used = white 16 %, remaining = white; centre shows N (bold, ~40 pt) and „M-დან" (13 pt). Right column: „პაკეტის ვადა", days (display) + „დღე", end date, tag „ავტოგანახლება" (SageTint/NavyDeep). Never render "6 / 8".
  - States: **expired** → white card, ring in `Danger`, „ვადაგასული" 24 pt Danger + red info panel + CTA „შეარჩიე პაკეტი". **used up** (count only) → tag „რეცხვა ამოიწურა" (DangerTint/Danger) + warning panel.
- **WashesCard (unlimited)** — same navy card. Top row: caption „პაკეტი" + badge „−20% ყველა რეცხვაზე" (SageTint). Headline „∞ ულიმიტო" (∞ 56 pt, word 34 pt bold). Hairline divider white 14 %. Bottom: „18 დღე დარჩა" (display) + end date + link „დეტალები ›" → PassDetail. Expired unlimited: white card, tag „ვადაგასული", CTA „განაახლე ულიმიტო".
- **QR button** — primary capsule (h 56, Navy, sh-2), leading QR glyph 22 pt, label „QR კოდის ჩვენება". Opens QRView.
- **Floating pill tab bar** — inset 10 pt sides, 28 pt from bottom (above home indicator), h 72, radius 36, Surface + hairline + sh-2. 5 equal tabs (client: მთავარი, რუკა, QR, მაღაზია, პროფილი; manager: ჯავშნები, სკანერი, პროფილი). Each tab: 22 pt SF Symbol-style outline icon (stroke 1.75) above 13 pt semibold label. Active: navy capsule (h 60, r 30) with white icon+label; inactive: Muted. Implement as custom overlay (`.safeAreaInset(edge: .bottom)`) replacing system `TabView` bar (`.toolbar(.hidden, for: .tabBar)`).
- **Card / List group** — Surface, radius 20/18, hairline + sh-1, padding 18 / horizontal 16. Rows separated by 1 pt Hairline (inset from leading icon).
- **List row** — 24 pt outline icon (Ink2) · title (body semibold) + subtitle (subheadline Muted) · trailing value or chevron (8×14, #B4BCC4, decorative). Destructive row title in Danger.
- **Chips** — capsule h 40, padding 16, Surface + hairline + sh-1; selected = Navy fill, white text.
- **Option card (package)** — radius 18, padding 16, sh-1; selected = 2 pt Navy inner stroke. Leading mini ring (44 pt) or ∞ disc; trailing price (bold) or badge.
- **Tags/badges** — capsule h 28, 13 pt bold. Variants: neutral (#F1F4F7/Ink2), ok, warn, bad, accent (SageTint/NavyDeep).
- **Plate** — Georgian plate: white, 1.5 pt Ink border, radius 6, left strip Navy with „GE" (decorative); text monospaced bold tracking 1.5.
- **Segmented control** — #F1F4F7 track, white selected pill with small shadow.
- **Fields** — h 56, radius 14, FieldFill + FieldStroke; focus = 2 pt Navy.
- **Section header** — title3 bold + flexible 1 pt Hairline to trailing edge.
- **Empty / state screens** — 88 pt SageTint circle with 40 pt Navy icon, title 20 pt bold, helper 16 pt Muted, optional CTA. ⚠ screens in boards = these states.
- **Car image** — transparent cut-out PNG, height 150 pt on Home (contain), soft elliptical floor shadow (Ink 26 %→0, blurred). Remote car images: request transparent PNG/WebP from backend asset as-is (no backend change; fall back to current `Theme.sedan`).
- **Points chip** — capsule with Champagne star + number.

## 6. Logo
- In-app wordmark: `autopass-lockup-primary.svg` (on white) / `-on-navy.svg` (splash). Import SVGs as Image Sets with *Preserve Vector Data* (Xcode 15+ supports SVG). Replace `MarkView` (Theme.swift) with the asset.
- App icon: `autopass-appicon-ios.png` (1024, no transparency, iOS masks corners — export a square-cornered version if Xcode warns; the SVG has rx, use `autopass-symbol` on Navy full-bleed for the asset).
- Minimum size: lockup 80 pt wide, symbol 16 pt. Clear space = x-height. See `logo/brand-sheet.png`.

## 7. Screens (per-screen notes)
Count flow = board-count.png (25). Unlimited flow = board-unlimited.png (24; „რეცხვა ამოიწურა" state not applicable). Data shown is example data.
| Screen (png) | Label | SwiftUI view | Notes |
|---|---|---|---|
| `home.png` | მთავარი | HomeView | Logo top-left, points chip; greeting; car name + plate; car 150 pt; WashesCard (count); QR button; shortcuts (ფილიალები/პაკეტები/ჯავშნები*); nearest branch card. |
| `state-expired.png` | ⚠ ვადაგასული პაკეტი | HomeView (pass end < today) | WashesCard expired state + red panel + CTA to packages. |
| `state-used.png` | ⚠ რეცხვა ამოიწურა | HomeView (pass.left == 0) | Count only. 0 remaining, warning panel, CTA „ახალი პაკეტი". |
| `branches.png` | ფილიალები · რუკა | BranchesView | Search field, segmented map/list, OSM map with pins, branch rows (104 pt photo, open status in Success). |
| `branch.png` | ფილიალის დეტალი | BranchesView › BranchDetail | Photo header, address, hours, actions. |
| `qr.png` | QR პასი | QRView | Car + plate, rotating QR (countdown), compact washes card (ring 84) with „დარჩენილია 6 რეცხვა / 8-დან", car chips. |
| `packages.png` | პაკეტის არჩევა | PackagesView | Car chips, 3 option cards (4/8/12), period chips, auto-renew switch, buy CTA. |
| `shop.png` | მაღაზია | ShopView › ShopCatalogView | Category chips, banner offers (photo + dark scrim, white text). |
| `shop-detail.png` | შეთავაზება · ყიდვა | ShopView › ShopDetailView | Offer detail + purchase with points. |
| `points.png` | ქულები · რეფერალები | PointsView | Points balance, referral link copy, history. |
| `state-points-empty.png` | ⚠ ცარიელი ისტორია | PointsView (noHistory) | Empty history state. |
| `state-vouchers-empty.png` | ⚠ ვაუჩერები არ არის | ShopOwnedListView (noVouchers) | Empty vouchers state. |
| `bookings.png` | ჯავშნები | (გამორთულია აპში) Copy: book/service/date/time | DISABLED feature — reference only. |
| `booking-new.png` | ახალი ჯავშანი | (გამორთულია აპში) Copy: service/date/time/car | DISABLED feature — reference only. |
| `cars.png` | ჩემი მანქანები | CarsView | Car cards with cut-out image + plate. |
| `state-no-cars.png` | ⚠ მანქანა არ არის | CarsView / HomeView (noCars) | Empty state + add car CTA. |
| `car-add.png` | მანქანის დამატება | CarsView (add) | Plate input (large plate preview) + fields. |
| `profile.png` | პროფილი | ProfileView | Avatar initials, rows (cars, package „პრემიუმი · დარჩენილია 6 რეცხვა 8-დან", points), settings, logout/delete. |
| `splash.png` | გაშვება | LaunchScreen / splash | Navy full-screen, on-navy lockup centred (LaunchScreen). |
| `login.png` | შესვლა | AuthView (login) | Lockup 44 pt, title, car, phone + password fields, CTA, register link. |
| `register-sms.png` | რეგისტრაცია · SMS | AuthView (register/SMS) | SMS code entry. |
| `m-agenda.png` | მენეჯერი · ჯავშნები | ManagerViews › ManagerAgendaView | Manager tab bar (3 tabs). Day chips, agenda list with status tags. |
| `m-scanner.png` | მენეჯერი · სკანერი | ManagerViews › ScannerScreen | Camera viewfinder. |
| `m-result.png` | მენეჯერი · დადასტურება | ScannerScreen.result(ScanHit) | Ring 180 pt + „დარჩენილია 6 რეცხვა 8-დან · დადასტურების შემდეგ — 5", confirm CTA. |
| `m-scan-fail.png` | ⚠ მენეჯერი · QR არასწორია | ScannerScreen (error / expired code) | Error state: invalid/expired QR. |
| `home-unlimited.png` | მთავარი · ულიმიტო | HomeView (unlimited pass, example) | As Home but WashesCard (unlimited); QR button → qr-unlimited. |
| `package-unlimited.png` | ულიმიტო პაკეტი | PassDetailView (unlimited, example) | Pass detail: savings this month (navy card), how it works rows, price example, history list (price paid + saving in Success), QR CTA. |
| `qr-unlimited.png` | QR პასი · ულიმიტო | QRView (unlimited) | QR + compact unlimited card („∞ ულიმიტო", days left, −20% badge). |
| `packages-unlimited.png` | პაკეტის არჩევა · ულიმიტო | PackagesView (unlimited) | Unlimited option card (∞ disc, −20% badge), discount explanation, period chips, auto-renew; sticky bottom CTA „გაგრძელება" with white fade. |
| `profile-unlimited.png` | პროფილი · ულიმიტო | ProfileView (unlimited) | Package row „∞ ულიმიტო · −20% · 18 დღე დარჩა" → pass detail. |
| `m-result-unlimited.png` | მენეჯერი · ულიმიტო | ScannerScreen.result (unlimited) | ∞ disc 180 pt, „ულიმიტო · −20%", days left, price line 48 ₾ (60 ₾ struck) −12 ₾, confirm. |
| `state-expired-unlimited.png` | ⚠ ვადაგასული · ულიმიტო | HomeView (unlimited expired) | Unlimited card expired (tag ვადაგასული) + red panel + CTA „განაახლე ულიმიტო". |

## 8. Booking (disabled)
`bookings` / `booking-new` are designed for completeness, but booking is **disabled in the app** — do not enable entry points or call booking APIs. Keep them out of navigation (or behind an off feature flag); no backend work.

## 9. Accessibility
Dynamic Type for all text; VoiceOver labels for icon-only controls (tab icons have visible labels), ring: `accessibilityLabel("დარჩენილია 6 რეცხვა 8-დან")`; unlimited: „ულიმიტო, ფასდაკლება 20 პროცენტი, 18 დღე დარჩა". Contrast ≥ AA; min 13 pt; tap targets ≥ 44 pt.
