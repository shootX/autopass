import SwiftUI

/// What a company car has instead of a package: the company's name and the washes it gave this car,
/// or the discount price the driver pays on site.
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
                if company.discount, let price = company.price {
                    Text(w.companyDriverPrice(price))
                        .textSecondary()
                        .foregroundStyle(Theme.ink2)
                }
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

/// The Packages tile of a company car: what the company gave it, and why nothing is sold here.
struct CompanyPackageView: View {
    let company: CompanyCar
    @Environment(\.appLanguage) private var lang
    private var w: Words { Words(lang: lang) }

    var body: some View {
        Screen {
            CompanyCard(company: company)
            Note(text: w.companyAssignsPackage, tone: .info)
        }
        .navigationTitle(w.pick("პაკეტები", "Packages", "Пакеты"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}

/// The manager's result for a company car: company, mode and what is left or what the driver pays, or why it can't wash.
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
                } else if let price = company.price {
                    VStack(spacing: Theme.Space.s4) {
                        Text(lariLabel(price.toPay))
                            .textDisplay()
                            .foregroundStyle(Theme.ink)
                        Text(w.companyPaysOnSite)
                            .textBodyStrong()
                            .foregroundStyle(Theme.ink)
                        Text(w.companyFullPrice(price))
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

/// A company named a car the driver already has in the app. The car, and the packages on it, join the company only
/// after this yes; a no keeps them the driver's. Swiping it away asks again on the next app start.
struct FleetInviteSheet: View {
    let invite: FleetInvite
    var onPostpone: () -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    /// The answer being sent: true for yes, false for no.
    @State private var sending: Bool?
    @State private var error = ""
    /// The server takes no answer any more: answered on another phone, or an administrator has to fix the car first.
    @State private var over = false

    private var w: Words { Words(lang: lang) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.s16) {
                Text(w.fleetInviteTitle(invite.company))
                    .textHero()
                    .foregroundStyle(Theme.ink)
                HStack(spacing: Theme.Space.s12) {
                    PlateView(plate: displayPlate(invite.plate))
                    if !invite.car.isEmpty {
                        Text(invite.car)
                            .textBodyStrong()
                            .foregroundStyle(Theme.ink2)
                    }
                }
                Text(w.fleetInviteBody)
                    .textSecondary()
                    .foregroundStyle(Theme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                if !error.isEmpty { Note(text: error, bad: true) }
                if over {
                    PrimaryButton(title: Words(lang: app.lang).gotIt) { app.dropFleetInvite(invite.id) }
                } else {
                    PrimaryButton(title: w.fleetInviteAccept, loading: sending == true) { answer(true) }
                    GhostButton(title: w.fleetInviteDecline) { answer(false) }
                        .disabled(sending != nil)
                }
            }
            .padding(Theme.Space.s22)
        }
        .presentationDetents([.medium, .large])
        .interactiveDismissDisabled(sending != nil)
        .onDisappear {
            // Swiped away without an answer: not again on this run.
            if app.fleetInvites.contains(where: { $0.id == invite.id }) { onPostpone() }
        }
    }

    private func answer(_ accept: Bool) {
        guard sending == nil else { return }
        sending = accept
        Task {
            defer { sending = nil }
            do {
                try await app.answerFleetInvite(invite.id, accept: accept)
            } catch APIError.inviteUnavailable(let message) {
                // The server's answer is final for this invite; a network error can be tried again.
                self.error = app.describe(APIError.server(message))
                self.over = true
            } catch {
                self.error = app.describe(error)
            }
        }
    }
}

extension Words {
    func fleetInviteTitle(_ company: String) -> String {
        let name = company.isEmpty ? pick("კომპანია", "A company", "Компания") : company
        return pick("\(name) ამ მანქანას თავის ავტოპარკში ამატებს", "\(name) wants to add this car to its fleet", "\(name) добавляет эту машину в свой автопарк")
    }

    var fleetInviteBody: String {
        pick(
            "ეს მანქანა აპში უკვე გაქვს. თუ დაეთანხმები, ის კომპანიის მანქანა გახდება: მას კომპანია მართავს, სანამ კომპანიისაა, აპიდან ვერ წაშლი, და თუ კომპანია მძღოლს შეცვლის, მანქანა და მასზე ნაყიდი პაკეტები ახალ მძღოლთან გადავა. თუ უარს იტყვი, მანქანა და პაკეტები შენთან რჩება.",
            "You already have this car in the app. If you agree, it becomes a company car: the company manages it, you can't remove it from the app while it's theirs, and if the company changes the driver, the car and the packages bought for it move to the new driver. If you say no, the car and its packages stay yours.",
            "Эта машина уже есть у вас в приложении. Если согласитесь, она станет машиной компании: ею управляет компания, удалить её из приложения, пока она у компании, нельзя, а если компания сменит водителя, машина и купленные для неё пакеты перейдут к новому водителю. Если откажетесь, машина и пакеты останутся у вас."
        )
    }

    var fleetInviteAccept: String { pick("ვეთანხმები", "I agree", "Согласен") }
    var fleetInviteDecline: String { pick("არ ვეთანხმები", "No, keep it mine", "Не согласен") }

    func companyCar(_ name: String) -> String {
        let label = pick("კომპანიის მანქანა", "Company car", "Машина компании")
        return name.isEmpty ? label : "\(label) · \(name)"
    }

    var companyDiscount: String { pick("ირეცხება კომპანიის ფასდაკლებით", "Washes at the company discount", "Моется со скидкой компании") }
    var companyModeWashes: String { pick("რეცხვის პაკეტით", "Wash package", "По пакету моек") }
    var companyModeDiscount: String { pick("ფასდაკლებით", "Discount", "Со скидкой") }

    /// A company car is never sold a package: the company gives it one (owner's rule, 2026-12-04).
    var companyAssignsPackage: String {
        pick(
            "ეს კომპანიის მანქანაა. მასზე პაკეტი არ იყიდება: პაკეტს კომპანია ანიჭებს.",
            "This is a company car. Packages aren't sold for it: the company gives it its package.",
            "Это машина компании. Пакет для неё не покупается: пакет назначает компания."
        )
    }

    var companyOnlyCars: String {
        pick(
            "შენი ყველა მანქანა კომპანიისაა. პაკეტს მათ კომპანია ანიჭებს, ყიდვა მხოლოდ პირად მანქანაზეა.",
            "All your cars belong to a company. The company gives them their package; packages are sold for private cars only.",
            "Все ваши машины принадлежат компании. Пакет им назначает компания, купить пакет можно только для личной машины."
        )
    }

    var companyPaysOnSite: String { pick("მძღოლი იხდის ადგილზე", "The driver pays on site", "Водитель платит на месте") }

    /// "Full price 30 ₾ · discount 50%"
    func companyFullPrice(_ price: CompanyPrice) -> String {
        let full = lariLabel(price.fullPrice)
        return pick("სრული ფასი \(full) · ფასდაკლება \(price.percent)%", "Full price \(full) · \(price.percent)% off", "Полная цена \(full) · скидка \(price.percent)%")
    }

    /// What the driver of a discount car pays at the wash.
    func companyDriverPrice(_ price: CompanyPrice) -> String {
        let pay = lariLabel(price.toPay)
        let full = lariLabel(price.fullPrice)
        return pick("ადგილზე იხდი \(pay) (\(full), −\(price.percent)%)", "You pay \(pay) on site (\(full), −\(price.percent)%)", "На месте платите \(pay) (\(full), −\(price.percent)%)")
    }

    func companyLeft(_ n: Int) -> String {
        pick("კომპანიას დარჩა \(n)", "\(n) left for the company", "У компании осталось \(n)")
    }

    /// Why the driver gets no code, or nil when the code works.
    func companyNote(_ company: CompanyCar) -> String? {
        if company.blocked {
            return pick("კომპანიის ანგარიში დაბლოკილია. QR კოდი არ მუშაობს.", "The company account is blocked. The QR code doesn't work.", "Аккаунт компании заблокирован. QR-код не работает.")
        }
        if !company.bodyConfirmed { return bodyCompanyNote }
        if !company.discount, company.washesLeft <= 0 {
            return pick("კომპანიას ამ მანქანისთვის რეცხვა არ დაუტოვებია.", "The company has no washes left for this car.", "Компания не оставила этой машине моек.")
        }
        if company.discount, company.price == nil {
            return pick("კომპანიას ამ ძარის ტიპზე ფასდაკლება არ აქვს. QR კოდი არ მუშაობს.", "The company has no discount for this body type. The QR code doesn't work.", "У компании нет скидки для этого типа кузова. QR-код не работает.")
        }
        return nil
    }

    func companyReason(_ code: String, fallback: String) -> String {
        switch code {
        case "no_washes": return pick("მანქანას რეცხვა აღარ დარჩა.", "The car has no washes left.", "У машины не осталось моек.")
        case "car_blocked": return pick("კომპანიის ეს მანქანა დაბლოკილია.", "This company car is blocked.", "Эта машина компании заблокирована.")
        case "company_blocked": return pick("კომპანია დაბლოკილია. რეცხვა ვერ დადასტურდება.", "The company is blocked. The wash can't be approved.", "Компания заблокирована. Мойку нельзя подтвердить.")
        case "body_unconfirmed": return pick("მანქანის ძარის ტიპი დადასტურებული არ არის. რეცხვა ვერ დადასტურდება.", "The car's body type is not confirmed. The wash can't be approved.", "Тип кузова машины не подтверждён. Мойку нельзя подтвердить.")
        case "discount_not_ready": return pick("მანქანა ფასდაკლებით ირეცხება, მაგრამ კომპანიას ამ ძარის ტიპზე ფასდაკლება არ აქვს.", "The car washes at a discount, but the company has no discount for this body type.", "Машина моется со скидкой, но у компании нет скидки для этого типа кузова.")
        default: return fallback.isEmpty ? pick("რეცხვა ვერ დადასტურდება.", "The wash can't be approved.", "Мойку нельзя подтвердить.") : fallback
        }
    }
}
