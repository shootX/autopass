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
- Splash was first white, then corrected to navy with the on-navy lockup and the same fade-in.
- Home bookings tile stays visible, muted, and does not call `book`.
- Counts use „დარჩენილია N რეცხვა“ and „M-დან“. No `N/M` on Home, QR, or the package detail. The manager result row still has the old form; that screen is phase 3.
- Package detail renew toggle only changes local state. There is no API to persist `renewal`.

### 2026-10-21 — Phase 2 fixes
- Splash is navy with the on-navy lockup and the same fade-in. The earlier white splash was a mistaken instruction.
- Booking tile stays, muted, caption „დროებით მიუწვდომელია“, no tap. VoiceOver reads that it is unavailable.
- Branch card is labeled „ფილიალი“. TODO: „უახლოესი“ only after location sorting.
- `PlanKind.unlimited` stays preview-only. Field names are a backend concern; no API change.

## 2026-10-26 — Company cars (corporate stage 2)

Needs backend PR shootX/autopass#38. A car in a company fleet comes from `mycars` with `company` (name) and `company_car` (`mode`, `washes_left`, `blocked`) → `Car.companyCar`.

### Decisions
- `AppModel.companyCar(plate:)` decides: a company car shows the company's washes on Home and QR instead of a package, unless the company car can't wash and the driver's own package for that plate still can.
- The company QR comes from `mycars/{id}/company-qr` (SVG, `X-QR-Expires`, 5 minutes), loaded the same way as a package code. No code while the company is blocked or a wash-package car has 0 washes. A discount car gets a code; the manager screen says the discount isn't ready until backend stage 3.
- The QR tab reloads cars every time it opens, because a company car's washes change with each wash.
- Manager scanner: `checkqr` with `kind: corporate` becomes a `ScanHit` with `company`; approval goes to `corporate-wash/{id}/approve`. Reasons are worded in the app from the `reason` code, with the server's `reason_text` as fallback.
- The cars list labels a company car and hides its remove action (the backend refuses it anyway).

## 2026-10-26 — Company discount price (corporate stage 3)

Needs backend PR shootX/autopass#39. A discount car's price comes as `discount` (`car_type`, `full_price`, `percent`, `to_pay`) in `mycars` → `company_car` and in `checkqr` → `corporate` → `CompanyPrice`. The driver pays `to_pay` on site; the app only shows it. A discount car with no price for its body type gets no QR (`CompanyCar.blocksQR`), the same way a wash-package car with 0 washes does. The approval call is the same for both modes.

## 2026-10-27 — Body type confirmed before packages and QR

Needs backend PR shootX/autopass#48. The server confirms a car's body type (one geoapi.ge type, or the driver's pick from geoapi.ge's list) and until then sells no package and gives no QR for that car; other cars work. The app only shows the state and sends the pick; every rule is on the server. A missing `body_status` (older server) reads as confirmed so nothing is blocked by the app alone. Packages bought before the change keep their QR (`body_legacy` on the server), so the QR screen still asks for a pass's code and shows the server's message when refused. Only support/admin can change a confirmed type.


## 2026-10-27 — Add car asks generation and modification

User rule: adding a car asks brand, model, year, generation and modification, all required; the photo comes on its own. The server refuses a geoapi.ge car without them (`generation_required`, `modification_required`) unless the catalog lists none for that year, so an app build without these steps can no longer add catalog cars. The body type comes from the modification's `body_type` (geoapi.ge added it 2026-10-27), else the generation's `body_type` or `body_types` list; several types still wait for the driver's pick on the car card.
## 2026-10-27 — Discount packages

App packages are washes or discount (`CatalogOffer.discount`, `WashPass.discount`, `PackageDiscount`). A discount package lasts 30 days at a percent off, unlimited or with a wash limit, and the driver pays the rest on site; the manager sees only that amount (`ScanHit.toPay`). "Has washes" is `WashPass.hasWashes` (an unlimited pass has `left` 0), never `left > 0`. The app must send `discount=1` to get them: older builds never see them.

## 2026-10-28 — Missing controls, points price, promo codes

Push has no vendor SDK: `PushRegistration` sends the APNs token to `device/apns`, the server sends to Apple itself (no OneSignal) in the language the app uploads with the token. `aps-environment` is not in `Autopass.entitlements` (2026-11-01): the free personal team cannot create a profile that includes Push, and putting it back breaks device signing. Add it only with a paid Apple Developer team. Auto-renewal is hidden everywhere in the app (owner, 2026-10-28) and off on the server (`AUTO_RENEW_ENABLED`); bring it back only together with a real recurring charge. Points are priced by the server (`points/price`, `points/quote`); the app never computes the charged total itself. New copy lives in `MoreWords.swift`.

## 2026-11-02 — Tech passport scan (standard flow)

The owner rejected the custom camera and whole-card OCR (2026-11-02) and chose the standard flow: Apple's system scanner (VisionKit `DataScannerViewController`) in two steps on the back side. Step 1 reads only the QR (`PassportParser.qr`): `PLATE/CERTIFICATE/MAKE MODEL`; never store or show the certificate number. Step 2 reads only text inside a narrow strip and offers a VIN (`VinCode`: 17 chars, ISO 3779 check digit); the driver confirms it (tap or "Use") or skips it. The year is picked from the catalog list, which opens by itself; there is no front-side scan. No photo is taken; the owner's fields are never read. Don't bring back frame voting or label parsing without the owner asking.


## 2026-11-03 — Confirmed audit fixes (Codex)

- Fleet-invite 429/5xx and unknown failures remain retryable. Only explicit final invite codes (`invite_gone`, `body_conflict`, `plate_taken`, `model_missing`) dismiss the answer controls. `reloadMe` updates pending invites too; the backend invites endpoint discovers new invitations without requiring a separate `/me` first.
- Tickets use the server's stock and a hard 20-per-request cap (also with older server responses). `my_tickets` supplies archived product detail in the companion backend; `ticketArchive` supplies detail when an offer leaves the catalog, with no purchase action (`left=0`). Signing out clears it.
- CI resolves SwiftPM in an isolated runner directory and retries only the observed “already exists in file system” artifact collision after clearing that task-owned directory. Other dependency/build errors still fail the run.
- Release this app before backend corrective migrations require consent on legacy fleet links. Body confirmation remains server-enforced; unconfirmed or category-mismatched paid packages are preserved but cannot generate a usable QR until resolved.

## 2026-11-06 — Giveaways removed (owner)

The owner took giveaways out of the app for now. A ticket is bought with points and points with money, so a paid entry for a prize reads as a lottery, which App Review allows only with a licence (Guideline 5.3.4). The shop shows vouchers only; `ShopProduct` has no `kind`; `tickets`, `my_tickets` and `tickets/buy` are not used. The backend and the website keep their giveaway parts. Bring giveaways back only with a licence or a free way to enter.

## 2026-11-15 — Android review fixes

Every Android change call in `DataStore.kt` runs inside `finish` (`withContext(NonCancellable)`): a screen closed mid-request no longer skips the refresh after a change the server already made (points after a voucher, cars after an edit, sign-out after account delete). Busy/refreshing flags use `remember`, not `rememberSaveable`, so a recreated activity never restores a spinner whose request was cancelled. Per-item sheets and cards are keyed by id. Building from a folder with Georgian letters needs `LANG`/`LC_ALL=en_US.UTF-8`, or the Kotlin daemon can't find the sources.

## 2026-11-15 — iOS branches map on Mapbox

The iOS branches map is Mapbox (`MapboxMaps` via SPM, no download token needed), like Android: wash-box pins, Tbilisi at zoom 10 until branches load, then the first branch at zoom 11, no scale bar or compass. The public token stays out of git: `Autopass.xcconfig` (base config of the target) includes the ignored `Secrets.xcconfig` with `MAPBOX_ACCESS_TOKEN = pk.…`, and `Info.plist` carries it as `MBXAccessToken`. Without it (CI, a fresh clone) the build passes and the tab shows the list only. A release build needs `Secrets.xcconfig` on the machine that archives it.

## 2026-11-15 — Android: invisible Georgian text, phone field

FiraGO's TrueType hinting fails in FreeType ("bad argument" at every size), and Android measures and draws text through FreeType, so every FiraGO string (all Georgian and Russian text) laid out at zero width and was invisible; iOS ignores hinting, so the same files work there. The Android copies in `res/font/firago_*.ttf` have the hinting removed (fpgm, prep, cvt, glyph instructions; outlines, metrics and cmap unchanged). Do not copy the iOS FiraGO files over them again. Phone fields keep digits only and show them grouped through `PhoneGrouping` (a VisualTransformation): grouping the stored text left the cursor behind each new space. `AppField` keeps the focused field above the keyboard while it slides up.

## 2026-11-15 — Branches map on OpenStreetMap (both apps)

Mapbox is gone from both apps. The map is MapLibre (Android `org.maplibre.gl:android-sdk` 13.0.2, the last release built with Kotlin 2.0; 13.1+ needs Kotlin 2.2. iOS `maplibre-gl-native-distribution` 6.x via SPM) with OpenStreetMap data in OpenFreeMap's Positron style (`https://tiles.openfreemap.org/styles/positron`): free, commercial use allowed, no token, account or secrets, so the map always shows and the list-only fallback is removed. On style load, labels switch to the app language (`name:ka`, else `name:<lang>`/`name:latin`); the style otherwise writes Latin and Georgian names together. Water, rivers and parks get the app's light blue and green. The pins are the app's own views drawn over the map and placed through the map projection on every camera move (Compose `Modifier.layout`, SwiftUI `.position`). No rotation or tilt, no logo or compass; the (i) attribution button stays in the map's bottom-right corner (OpenStreetMap/OpenMapTiles/OpenFreeMap credit is required).


## 2026-11-15 — Shop, vouchers and points switched off

At this stage the shop tab, vouchers and points are hidden in both apps behind one flag: `Features.shop` (`Autopass/Features.swift`) and `Features.SHOP` (`android/.../Features.kt`). Off, the tab bar has four tabs (profile is tab 3), the home points pill and the profile rows "my points" and "my vouchers" are gone; the referral sharing on the points screen goes with them. The screens, routes, server calls and the backend stay as they are, so setting the flag to `true` on both brings everything back. The Android `shop` snapshot renders `ShopScreen` on its own so it stays covered while hidden.
