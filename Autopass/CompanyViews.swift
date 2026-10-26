import SwiftUI

/// What a company car has instead of a package: the company's name and the washes it gave this car.
struct CompanyCard: View {
    let company: CompanyCar
    @Environment(\.appLanguage) private var lang
    private var w: Words { Words(lang: lang) }

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Space.s14) {
            Image(systemName: "building.2")
                .appFont(size: 26, weight: .semibold)
                .foregroundStyle(Theme.navy)
                .frame(width: 56, height: 56)
                .background(Theme.sageTint, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Space.s4) {
                Text(w.companyCar(company.company))
                    .textBadge()
                    .foregroundStyle(Theme.muted)
                Text(company.discount ? w.companyDiscount : w.washesLeft(company.washesLeft))
                    .textBodyStrong()
                    .foregroundStyle(Theme.ink)
                if let note = w.companyNote(company) {
                    Text(note)
                        .textSecondary()
                        .foregroundStyle(Theme.danger)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(Theme.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .accessibilityElement(children: .combine)
    }
}

/// The manager's result for a company car: company, mode and what is left, or why it can't wash.
struct CompanyScanResult: View {
    let hit: ScanHit
    let company: CompanyScan
    let approved: Bool
    let busy: Bool
    let notice: String
    let error: String
    let onApprove: () -> Void
    let onRescan: () -> Void
    @Environment(\.appLanguage) private var lang
    private var w: Words { Words(lang: lang) }

    private var carLeft: Int { max(0, hit.total - (approved ? 1 : 0)) }
    private var companyLeft: Int { max(0, company.companyLeft - (approved ? 1 : 0)) }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Space.s16) {
                Text(w.companyCar(company.name))
                    .textBodyStrong()
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                if !hit.person.isEmpty {
                    Text(hit.person)
                        .textSecondary()
                        .foregroundStyle(Theme.ink2)
                }
                if !hit.plate.isEmpty {
                    PlateView(plate: displayPlate(hit.plate), large: true)
                }
                Tag(text: company.discount ? w.companyModeDiscount : w.companyModeWashes, kind: company.discount ? .warn : .accent)
                if !company.discount {
                    VStack(spacing: Theme.Space.s4) {
                        Text("\(carLeft)")
                            .textDisplay()
                            .foregroundStyle(Theme.ink)
                        Text(w.washesLeft(carLeft))
                            .textBodyStrong()
                            .foregroundStyle(Theme.ink)
                        Text(w.companyLeft(companyLeft))
                            .textSecondary()
                            .foregroundStyle(Theme.muted)
                    }
                    .padding(.vertical, Theme.Space.s8)
                    .accessibilityElement(children: .combine)
                }
                if !notice.isEmpty {
                    Tag(text: notice, kind: .ok)
                }
                if !company.canApprove {
                    Note(text: w.companyReason(company.reason, fallback: company.reasonText), bad: true)
                }
                if !error.isEmpty { Note(text: error, bad: true) }
                if company.canApprove, !approved {
                    PrimaryButton(title: w.key(.approve), icon: "checkmark", loading: busy, action: onApprove)
                        .padding(.top, Theme.Space.s8)
                }
                TextButton(title: w.key(.rescan), action: onRescan)
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.top, Theme.Space.s28)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.background)
    }
}

extension Words {
    func companyCar(_ name: String) -> String {
        let label = pick("კომპანიის მანქანა", "Company car", "Машина компании")
        return name.isEmpty ? label : "\(label) · \(name)"
    }

    var companyDiscount: String { pick("ირეცხება კომპანიის ფასდაკლებით", "Washes at the company discount", "Моется со скидкой компании") }
    var companyModeWashes: String { pick("რეცხვის პაკეტით", "Wash package", "По пакету моек") }
    var companyModeDiscount: String { pick("ფასდაკლებით", "Discount", "Со скидкой") }

    func companyLeft(_ n: Int) -> String {
        pick("კომპანიას დარჩა \(n)", "\(n) left for the company", "У компании осталось \(n)")
    }

    /// Why the driver gets no code, or nil when the code works.
    func companyNote(_ company: CompanyCar) -> String? {
        if company.blocked {
            return pick("კომპანიის ანგარიში დაბლოკილია. QR კოდი არ მუშაობს.", "The company account is blocked. The QR code doesn't work.", "Аккаунт компании заблокирован. QR-код не работает.")
        }
        if !company.discount, company.washesLeft <= 0 {
            return pick("კომპანიას ამ მანქანისთვის რეცხვა არ დაუტოვებია.", "The company has no washes left for this car.", "Компания не оставила этой машине моек.")
        }
        return nil
    }

    func companyReason(_ code: String, fallback: String) -> String {
        switch code {
        case "no_washes": return pick("მანქანას რეცხვა აღარ დარჩა.", "The car has no washes left.", "У машины не осталось моек.")
        case "car_blocked": return pick("კომპანიის ეს მანქანა დაბლოკილია.", "This company car is blocked.", "Эта машина компании заблокирована.")
        case "company_blocked": return pick("კომპანია დაბლოკილია. რეცხვა ვერ დადასტურდება.", "The company is blocked. The wash can't be approved.", "Компания заблокирована. Мойку нельзя подтвердить.")
        case "discount_not_ready": return pick("მანქანა ფასდაკლებით ირეცხება, მაგრამ კომპანიას ფასდაკლების პაკეტი ჯერ არ აქვს.", "The car washes at a discount, but the company has no discount package yet.", "Машина моется со скидкой, но у компании пока нет пакета скидки.")
        default: return fallback.isEmpty ? pick("რეცხვა ვერ დადასტურდება.", "The wash can't be approved.", "Мойку нельзя подтвердить.") : fallback
        }
    }
}
