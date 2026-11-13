# Autopass for Android

The Android version of the Autopass app. It talks to the same backend (`https://autopass.ge/api`) and follows the
iOS app in `../Autopass` screen by screen: same colours (`docs/DESIGN.md`), FiraGO / Montserrat fonts, the same
Lottie splash and the same texts in Georgian, English and Russian.

Stack: Kotlin, Jetpack Compose (Material 3 widgets restyled to the Autopass tokens), OkHttp, Lottie, Coil.
Min Android 8.0 (API 26), target API 35. Application id `ge.autopass.app`.

## Build

```sh
cd android
./gradlew assembleDebug          # app/build/outputs/apk/debug/app-debug.apk
./gradlew testDebugUnitTest      # unit tests + screenshot tests (Paparazzi)
./gradlew recordPaparazziDebug   # refresh the screenshots in app/src/test/snapshots
```

A debug build can point at another server: `./gradlew assembleDebug -PautopassServer=https://staging.autopass.ge`.
Google Maps on the branches tab needs an Android Maps key: `-PmapsApiKey=...` or the `MAPS_API_KEY` environment
variable (a CI secret). Without it the tab shows the branch list only.
CI (`.github/workflows/android.yml`) runs the tests and uploads the debug APK as an artifact on every PR that touches `android/`.

## Layout

| iOS | Android |
|---|---|
| `Server.swift`, `APIClient.swift`, `JSONValue.swift` | `data/Server.kt`, `data/ApiClient.kt`, `data/Json.kt` |
| `KeychainStore.swift` | `data/Storage.kt` (`SecureStore`: EncryptedSharedPreferences + Android Keystore) |
| `AppModel.swift` | `AppModel.kt` (ViewModel with Compose state) |
| `Copy.swift`, `Words` extensions | `i18n/Copy.kt`, `i18n/Words.kt` |
| `Theme.swift`, `Components.swift` | `ui/theme/Theme.kt`, `ui/Components.kt` |
| `SplashView.swift`, `AuthView.swift`, `RootView.swift` | `ui/SplashScreen.kt`, `ui/AuthScreen.kt`, `ui/RootScreen.kt` |
| `DataStore*.swift`, `Models.swift`, `PackagePlan.swift` | `DataStore.kt`, `data/Domain.kt`, `data/CarCatalog.kt` |
| `HomeView`, `PackagesView`, `PackageDetailView` | `ui/HomeScreen.kt`, `ui/PackagesScreen.kt`, `ui/PackageDetailScreen.kt` |
| `QRView` (ShieldBox, brightness) | `ui/QRScreen.kt`, `ui/QrViews.kt` (FLAG_SECURE, full brightness) |
| `InAppCheckout` (WKWebView) | `ui/Checkout.kt` (WebView) |
| `CarsView`, `CarColors`, `CarBodyViews` | `ui/CarsScreen.kt`, `ui/CarBodyCard.kt` |
| `BranchesView` (MapKit) | `ui/BranchesScreen.kt` (Google Maps) |
| `ShopView`, `VoucherHistoryView`, `PointsView` | `ui/ShopScreen.kt`, `ui/PointsScreen.kt` |
| `ProfileView`, `AccountViews` | `ui/ProfileScreen.kt`, `ui/AccountScreens.kt` |

## Session

As on iOS: the short-lived access token stays in memory; the `ap_refresh` cookie is kept only in encrypted storage
and sent by hand to `refresh` and `refresh/logout`. A 401 triggers one refresh; only a 401 from `refresh` signs out.
The encrypted prefs are excluded from Android backups.

## Stages

1. Base: API, session, sign-in, registration, password reset, languages, tab bar, splash, profile basics. Done.
2. Driver screens: home, cars and catalog, packages and Flitt checkout, QR, branches map, shop, points, profile pages. Done.
3. Manager screens: agenda, QR scanner (CameraX + ML Kit), stats. Done.
4. Tech passport scan with Google ML Kit (QR, then VIN), review card and catalog match. Done.
5. Push through Firebase Cloud Messaging (needs a backend change: the server only sends APNs today).
