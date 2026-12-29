# autopass

## დოკუმენტაცია

ყოველი agent მუშაობის წინ კითხულობს `docs/MEMORY.md`, `docs/TASKS.md` და `docs/RULES.md`.

ყოველი დავალების შემდეგ იმავე PR-ში ანახლებს `docs/TASKS.md`-ს და `docs/MEMORY.md`-ს. ჩანაწერს აქვს თარიღი `YYYY-MM-DD`.

ერთი agent ერთ დროს ერთ დავალებას იღებს.

## რეპოზიტორიის სტრუქტურა

2026-12-25-დან ერთ რეპოზიტორიაშია ყველაფერი (GeocarAPP აქ შემოვიდა მთელი ისტორიით):

| საქაღალდე | რა არის |
|---|---|
| `backend/` | Laravel API და ადმინი (სერვერი) |
| `gewash/`, `lending/` | ვები (სერვერი) |
| `ios/` | iOS აპი (SwiftUI, `ios/Autopass.xcodeproj`); აპის დოკუმენტაცია `ios/docs/`-ში |
| `android/` | Android აპი (Kotlin + Compose) |

სერვერის deploy სკრიპტი (`/opt/projects/autopass/deploy/contabo-auto-deploy.sh`) მხოლოდ სერვერზეა, ამ რეპოში არ არის; `deploy-contabo.yml` მას SSH-ით უშვებს.

GitHub checks: `ios.yml` მხოლოდ `ios/`-ის ცვლილებაზე ეშვება, `android.yml` მხოლოდ `android/`-ზე, `product-checks.yml` PR-ზე აპის ცვლილებას ტოვებს. `main`-ზე ყოველი push მოწმდება, მაგრამ Deploy Contabo სერვერს არ ეხება, თუ ბოლო deploy-ის შემდეგ მხოლოდ `ios/` ან `android/` შეიცვალა.

აპზე მუშაობისას წაიკითხე `ios/docs/MEMORY.md` და `ios/docs/TASKS.md`.
