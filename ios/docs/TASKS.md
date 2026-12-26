# Autopass — implementation plan (design v5)

Constraints for every phase: **UI only — no backend / APIClient / model changes**; **booking stays disabled** (no entry points, no API calls); Georgian copy via `Copy.swift`; light mode; keep existing navigation/data flow; each phase = **one PR** with before/after screenshots vs `docs/design/screens/`.

## Phase 1 — Tokens + base components (PR 1)
- [x] Add Color Sets (`Assets.xcassets/Colors/*`) per DESIGN.md §1; set `AccentColor` = #133A6B.
- [x] Rewrite `Theme.swift` to the new tokens (keep old names as deprecated aliases during migration if needed); remove `MarkView`, add logo Image Sets (lockup primary / on-navy / symbol) and new `AppIcon`.
- [x] `Components.swift`: `card()`, `floating()` modifiers (sh-0/1/2), `PrimaryButton`, `GhostButton`, `TextButton`, `Chip`, `Tag(kind:)`, `PlateView`, `ListRow`, `SectionHeader`, `SegmentedRing(left:total:)`, `EmptyState`, `FieldStyle`.
- [x] `FloatingTabBar` (labels under all icons, active navy capsule) wired in `RootView` for client (5) and manager (3) tabs.
- [x] Typography helpers (Dynamic Type, min 13 pt).
- Acceptance: SwiftUI previews of each component match DESIGN.md; AA contrast; no API diff.

### 2026-10-21
Phase 1 done. `xcodebuild` Debug iOS Simulator succeeded. `forest` / `lime` removed. `foam`, `field`, `line`, and `panelMuted` alias the new tokens until phase 2/3 restyle those screens. No API or model diff. Phase 2 not started.

## Phase 2 — Home + QR (PR 2)
- [x] `HomeView`: header (logo, points chip), greeting, car + plate, car image 150 pt + floor shadow, `WashesCard` count & unlimited variants (driven by existing pass data; unlimited/discount only if the model already exposes it — otherwise leave a TODO, no backend change), QR button, shortcuts, nearest branch.
- [x] States: expired, used-up (count), expired-unlimited, no-cars.
- [x] `QRView`: compact washes card (count / unlimited), car chips, countdown.
- [x] Splash: navy field, on-navy lockup, fade-in (`splash.png`).
- [x] Package detail (count + unlimited) included in this phase because the phase 2 request asked for it. Catalog, auth, and the rest of phase 3 are untouched.
- Acceptance: matches `home*.png`, `state-*.png`, `qr*.png`; splash background differs from the navy mockup on purpose.

### 2026-10-21
Phase 2 done on `phase-2-design`. `xcodebuild` Debug iOS Simulator succeeded. Live passes stay `PlanKind.count` (`WashPass` has no unlimited/discount fields). Unlimited screens use preview data. Booking tile is visible and disabled. No API diff. Phase 3 not started.

## Phase 3 — Remaining screens (PR 3)
- [ ] Auth (login, register-SMS), Packages (count + unlimited, sticky CTA), PassDetail (unlimited savings/history if data exists), Branches (map + list, detail), Shop (catalog, detail, empty vouchers), Points (+ empty), Cars (list, add, empty), Profile (count + unlimited row), Manager (agenda, scanner, result count + unlimited, scan fail).
- [ ] Bookings screens: **not wired** (feature disabled) — optional static views behind an off flag only.
- Acceptance: all screens vs board-count / board-unlimited; contrast AA; no backend changes.

## 2026-10-26 — Company cars (corporate stage 2)
- [x] `Car.companyCar` from `mycars`; company card on Home and QR instead of a package.
- [x] Company QR from `mycars/{id}/company-qr`, refreshed on expiry and after a screenshot like the package code.
- [x] Manager scanner: company result (company, mode, washes on the car and for the company, reason) and approval through `corporate-wash/{id}/approve`.
- [x] Cars list: company label, no remove for a company car.
- [x] Discount details (full price, percent, amount to pay) after backend stage 3 (see below).

## 2026-10-26 — Company discount price (corporate stage 3)
- [x] `CompanyPrice` from `company_car.discount` (`mycars`) and `corporate.discount` (`checkqr`).
- [x] Driver: the company card says what the driver pays on site; no QR when the body type has no discount.
- [x] Manager: a discount car shows the amount to pay, the full price and the percent.

## 2026-10-26 — Body type from the catalog (backend autopass PR #46)
- [x] `Car.carType` from `mycars` → `car_type` (the car's own type from the catalog, else its model's); the cars list shows it next to the year.
- [x] `BodyLabel` knows all 16 backend keys (panel van, bus, truck, chassis cab, flatbed truck, tractor unit added) and reads snake_case or spaced names.
- [x] Package options show the body type label, not the raw key.

## 2026-10-26 — Body type from brand, model and year (backend autopass PR #47)
- [x] Add car: brand → model → year, then `GET /api/cars/body-types`. One type is shown, not picked; several (a sedan and a wagon) open a body type step, and the pick is sent as `car_type`.
- [x] Generation and trim steps removed from the form: the server takes the newest generation of the type for the name and photo.

## 2026-10-27 — Body type confirmed before packages and QR (backend autopass PR #48)
- [x] `Car.bodyStatus` (`confirmed` / `choose` / `unknown`), `bodyTypes`, `bodyIncomplete` from `mycars`; `carType` is empty until confirmed (no fallback to the model's type when the server sends a status). `CompanyCar.bodyConfirmed`; an unconfirmed company car gets no code.
- [x] Cars: a car whose type waits shows a card: pick one of the server's types (`POST mycars/{id}/body`) or check again (`POST mycars/{id}/body/check`). Packages: the selected car's card instead of offers. Company card and manager scanner say why there is no code (`body_unconfirmed`).
- [x] Add car: the body type pick is optional; one type is shown, several can be picked now or later, none says the type will be confirmed later.
- [ ] Not built here (no Xcode on Linux): check the macOS CI build, then on a device: a car with several types, the pick, a company car before and after the pick, the QR of an old package.


## 2026-10-27 — Add car: generation and modification are required (backend autopass, same day)
- [x] Add car: brand → model → year → generation → modification → fuel. Generation and modification come from `GET /api/cars/models/{id}/generations?brand_id&year` and `.../generations/{id}/modifications?year`, and are sent as `generation_id` / `modification_id`. A step the catalog has nothing for in that year is not asked; a model from the server's own list (catalog down) stops at the year.
- [x] The generation's photo shows once the modification is picked. No body type step: the server reads the type from the modification (or the generation) and a car still waiting shows the existing body card.
- [ ] Not built here (no Xcode on Linux): check the macOS CI build, then add a Ford Focus 2019 on a device.

## 2026-10-27 — Discount packages (backend autopass, same day)
- [x] Packages screen: `packages?discount=1` lists washes and discount packages; discount ones in their own section (percent, unlimited or N washes in 30 days, full price → what the driver pays on site, one price). Any package is bought by `package_id`.
- [x] My packages: a discount pass shows a "−X% · Y ₾ on site" tag; an unlimited one says "Unlimited" and uses the designed unlimited plan (Home card, detail with the saved amount). Each pass keeps its own QR, so a driver with a washes and a discount package shows the one to use.
- [x] Manager scan: a discount package shows only "To pay: X ₾" (user rule) and, when unlimited, no washes count.
- [ ] Not built here (no Xcode on Linux): check the macOS CI build, then buy a discount package on a device and scan it as a manager.

## 2026-10-28 — Missing controls (audit I1–I12) and points price / promo codes (backend autopass PR #52)
- [x] Push: the app asks for permission once signed in and sends the raw APNs token to `POST device/apns`; the server sends to Apple itself (no SDK, no OneSignal). `Autopass.entitlements` adds `aps-environment`.
- [x] Profile: phone change (SMS to the new number), email with code, password change (SMS to the signed-in number), three notification switches (`push_settings`), Help (FAQ + contacts from the admin).
- [x] Points: price of 1 point with the admin discount, `points/quote` total, promo code at purchase, "Have a promo code?" activation (points code credits now, discount code opens the purchase).
- [x] Auto-renewal hidden (owner, 2026-10-28): no switch on the purchase screen or package detail, no "Auto-renew" tag; purchases send `renewal: false`.
- [x] Branches: filter by service; rate a branch once (`myreviews/add`).
- [x] Cars: edit plate (not on a fleet car) and fuel.
- [x] Manager: tap a booking to confirm, finish, move (date + time) or cancel; Stats screen from `manager/report`.
- [x] Sign-up: invite code field, filled from a `geocar://ref?code=` or `/ref/CODE` link.
- [ ] Not built here (no Xcode on Linux): check the macOS CI build. On a device: push arrives (needs the Apple key in Admin > Push and Push capability on the App ID), promo purchase, manager move.

## 2026-10-28 — Push language (backend: OneSignal removed)
- [x] `device/apns` also sends the app language; changing the language in the profile uploads the token again, so pushes arrive in the language the app shows.

## 2026-11-01 — Add a car by scanning the tech passport
- [x] Add car: "Scan the tech passport" button. Camera or a photo from the library; Apple Vision reads text and the QR on the phone, the photo is never sent or kept, the owner's fields are not read.
- [x] Fills plate (A / QR), brand (D.1), model (D.3), year (B, front side), fuel (P.3; petrol leaves the grade to the driver), VIN (E), colour (R). Generation and modification only when the catalog leaves one (engine size P.1 and trim words narrow the modifications); body type rules unchanged.
- [x] VIN and colour fields on the add and edit forms (optional); sent as `vin`, `color` (autopass backend, same date).
- [ ] Not built here (no Xcode on Linux): check the macOS CI build, then try a real tech passport on a device (back, then front for the year).

## 2026-11-01 — Tech passport scan: live camera, QR, VIN accuracy, review card (owner's spec)
- [x] Add car opens with two cards: "Scan the tech passport" (recommended) and "Fill in by hand" (the old form).
- [x] Live camera (`PassportCameraController`) with a card-shaped frame; Vision reads only inside the frame about three times a second; nothing is recorded or sent. Status line ("Looking…", "Reading the data…"), chips for plate / make and model / VIN, green check + haptic, then it closes by itself. "From a photo" and, after 8 s, "Continue with what was found".
- [x] QR format (owner's card, 2026-11-01): `PLATE/CERTIFICATE/MAKE MODEL`, e.g. `KX074XK/AJA8980191/SUBARU CROSSTREK SPORT`. Certificate number unused; make and model split by the catalog brand. The QR has no VIN, year or colour.
- [x] VIN: frames vote (`PassportVotes`, two agreeing frames), ISO 3779 check digit (`VinCode`), Vision's top 3 guesses, a VIN split in two words or glued to the label "E". Fixed: the old fallback could take "E" + 16 VIN characters.
- [x] Review card (`PassportReviewView`): plate, make, model, year, VIN, colour all editable; catalog match and VIN check shown; "Scan the front (year)" when the year is missing.
- [ ] Not built here (no Xcode on Linux): macOS CI build, then a device test with a real card.

## 2026-11-01 — Tech passport scan: clearer steps, make always found
- [x] Camera walks through named steps: "Step 1 of 2 — back of the tech passport" (why: QR gives plate, make, model; text gives VIN), then "Step 2 of 2 — turn it over: front side" (only the year, field B; personal data not read; can be skipped). Green check between the steps.
- [x] Make: the system QR reader (AVCaptureMetadataOutput) runs next to Vision; the QR's make and model win over printed text in the review card; with no make read, the catalog make is searched in all the card's text; "Pick the make from the list" when unsure. Label OCR variants (D.l, D,1) accepted.
- [ ] Device test with a real card.

## 2026-11-02 — Tech passport scan rebuilt to the standard flow (owner's choice: QR + VIN with Apple's scanner)
- [x] Replaced the custom camera, frame voting and whole-card text reading with Apple's system scanner (`DataScannerViewController`, the one in Camera and Notes).
- [x] Step 1 of 2: QR code in a square frame → plate, make and model. A QR that is not the tech passport's says so.
- [x] Step 2 of 2: VIN line (field E) in a narrow strip; the scanner highlights text, the found VIN shows with its check-digit state; tap it or press "Use", or "Without the VIN".
- [x] Review card: plate, make, model, VIN (editable, catalog match). Then the form opens the year list by itself. No front-side scan, no photo picker.
- [ ] Not built here (no Xcode on Linux): macOS CI build, then a device test with a real card.

## 2026-11-02 — Tech passport review card came up empty (owner's device test)
- [x] Cause: the review sheet was driven by a Bool, so it could show the values from before the scan. It now gets the scan as its item, and the fields start from it.
- [x] The plate is typed by the driver (owner's rule); the scan fills make, model and VIN.
- [ ] Device test again.

## 2026-11-03 — Plate keyboard after the scan, colour list (owner)
- [x] Review card after the scan: the plate field is the GE plate field (letters, then the number pad, then letters: AA-123-AA) and its keyboard opens by itself.
- [x] Colour: `ColorField` on the add and edit forms. 21 common colours (owner's list) in the app's language, with a swatch; three typed letters bring suggestions ("თეთ" → თეთრი, "whi" → White); a list button opens all colours plus "Other" to type any colour. A listed colour is stored by its English name (`CarColors`), so the admin reads one value.
- [ ] Device test.


## 2026-11-03 — Confirmed audit fixes (Codex)
- [x] Preserve retry controls on temporary fleet-consent failures; refresh pending invites with `/me`.
- [x] Cap ticket quantity at 20 and honor server stock; open archived owned-ticket detail using the history payload.
- [x] Isolate SwiftPM resolution and retry only its known artifact collision.
- [ ] Verify simulator CI and on-device consent accept/decline, and a temporary server error followed by retry.
- [ ] Distribute the updated app before the accompanying backend consent/body corrective migrations.

## 2026-11-06 — Giveaways removed
- [x] Giveaways (tickets) are out of the app: shop sections, ticket model, `tickets/buy`, copy, tests in TESTING.md and the App Review notes. The backend still has them; the app ignores `tickets` and `my_tickets` in `shop/home`.

## 2026-12-26 — Optional password sign-in
- [x] Sign-in screen: "Sign in with a password" (phone + password, `POST login`), back to the SMS code. Profile > "Set a password" / "Change password" (`PasswordView`: `password/code` then `password`).
- [ ] Device test.
