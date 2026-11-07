import SwiftUI
import UIKit

struct PointsView: View {
    @Environment(AppModel.self) private var app
    @State private var rows: [PointTx] = []
    @State private var people: [ReferralPerson] = []
    @State private var link = ""
    @State private var error = ""
    @State private var notice = ""
    @State private var amount = ""
    @State private var buying = false
    @State private var busy = false
    @State private var checkout: CheckoutPage?
    @State private var price: PointsPrice?
    @State private var promo = ""
    @State private var appliedPromo = ""
    @State private var quote: PointsQuote?
    @State private var promoError = ""
    @State private var activating = false
    @State private var activateCode = ""
    @State private var activateBusy = false
    @State private var activateError = ""

    private var w: Words { Words(lang: app.lang) }

    var body: some View {
        Screen {
            balance
            if let price { priceLine(price) }
            PrimaryButton(title: app.text(.buyPoints), action: { buying = true })
            TextButton(title: w.havePromo) {
                activateCode = ""
                activateError = ""
                activating = true
            }
            .frame(maxWidth: .infinity)
            if !notice.isEmpty { Note(text: notice) }
            if !error.isEmpty { Note(text: error, bad: true) }
            if !link.isEmpty {
                SectionHeader(title: app.text(.yourLink))
                    .padding(.top, Theme.Space.s16)
                linkField
            }
            referrals
            SectionHeader(title: app.text(.history))
                .padding(.top, Theme.Space.s16)
            history
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task { await reload() }
        .sheet(isPresented: $buying) { buySheet }
        .sheet(isPresented: $activating) { activateSheet }
        .fullScreenCover(item: $checkout) { page in
            InAppCheckout(url: page.url) { paid in
                checkout = nil
                Task {
                    await reload()
                    if paid == false { error = app.text(.paymentFailed) }
                }
            }
            .ignoresSafeArea()
        }
    }

    private var balance: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s4) {
            Text(app.text(.myPoints))
                .textSecondary()
                .foregroundStyle(Theme.ink2)
            Text((app.user?.spendable ?? 0).formatted())
                .appFont(size: 64, weight: .bold, relativeTo: .largeTitle)
                .tracking(-1)
                .foregroundStyle(Theme.ink)
            Text(app.text(.pointPurpose))
                .textSecondary()
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .padding(.bottom, Theme.Space.s8)
    }

    private var linkField: some View {
        HStack(spacing: Theme.Space.s12) {
            Text(link)
                .appFont(.body, weight: .regular)
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: Theme.Space.s8)
            Button {
                UIPasteboard.general.string = link
                notice = app.text(.copied)
            } label: {
                Text(app.text(.copyLink))
                    .textBodyStrong()
                    .foregroundStyle(Theme.navy)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            if let url = URL(string: link) {
                ShareLink(item: url) {
                    Image(systemName: "square.and.arrow.up")
                        .appFont(size: 18, weight: .semibold)
                        .foregroundStyle(Theme.navy)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(app.text(.share))
            }
        }
        .padding(.leading, Theme.Space.s16)
        .padding(.trailing, Theme.Space.s8)
        .frame(minHeight: Theme.Space.button)
        .background(Theme.fieldFill, in: RoundedRectangle(cornerRadius: Theme.Radius.field))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.field).strokeBorder(Theme.fieldStroke, lineWidth: 1))
    }

    private var referrals: some View {
        HStack(alignment: .center, spacing: Theme.Space.s12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(app.text(.referrals))
                    .textBodyStrong()
                    .foregroundStyle(Theme.ink)
                Text(app.text(.refEarn))
                    .textSecondary()
                    .foregroundStyle(Theme.muted)
                if !people.isEmpty {
                    Text(people.map(\.name).joined(separator: ", "))
                        .textSecondary()
                        .foregroundStyle(Theme.ink2)
                        .padding(.top, Theme.Space.s4)
                }
            }
            Spacer(minLength: Theme.Space.s8)
            Text("\(app.user?.referralsCount ?? people.count)")
                .textDisplay()
                .foregroundStyle(Theme.ink)
        }
        .padding(Theme.Space.s18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    @ViewBuilder
    private var history: some View {
        if rows.isEmpty {
            EmptyState(icon: "clock", title: app.text(.noHistory), message: w.pointsEmptyHint)
                .padding(.vertical, Theme.Space.s28)
                .card()
        } else {
            ListGroup {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    historyRow(row, divider: index < rows.count - 1)
                }
            }
        }
    }

    private func historyRow(_ row: PointTx, divider: Bool) -> some View {
        HStack(alignment: .center, spacing: Theme.Space.s12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(row.comment.isEmpty ? app.text(.points) : row.comment)
                    .textBodyStrong()
                    .foregroundStyle(Theme.ink)
                Text(stamp(row.created))
                    .textSecondary()
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: Theme.Space.s8)
            Text(row.points > 0 ? "+\(row.points)" : "\(row.points)")
                .textBodyStrong()
                .monospacedDigit()
                .foregroundStyle(row.points > 0 ? Theme.success : Theme.ink)
        }
        .padding(.horizontal, Theme.Space.s16)
        .padding(.vertical, Theme.Space.s12)
        .frame(minHeight: Theme.Space.row)
        .overlay(alignment: .bottom) {
            if divider {
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)
                    .padding(.horizontal, Theme.Space.s16)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func priceLine(_ price: PointsPrice) -> some View {
        HStack(spacing: Theme.Space.s8) {
            Text(w.pointPrice)
                .textSecondary()
                .foregroundStyle(Theme.muted)
            Spacer(minLength: Theme.Space.s8)
            if price.discountPercent > 0 {
                Text(lariLabel(price.pointPrice))
                    .textSecondary()
                    .strikethrough()
                    .foregroundStyle(Theme.muted)
                Tag(text: "−\(price.discountPercent)%", kind: .accent)
            }
            Text(lariLabel(price.finalPrice))
                .textBodyStrong()
                .foregroundStyle(Theme.ink)
        }
        .accessibilityElement(children: .combine)
    }

    private var buySheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.s16) {
                Text(app.text(.buyPoints))
                    .textHero()
                    .foregroundStyle(Theme.ink)
                if let price { priceLine(price) }
                Entry(title: app.text(.amount), text: $amount, kind: .number)
                if let price {
                    Text(w.pointsRange(price.min, price.max))
                        .textSecondary()
                        .foregroundStyle(Theme.muted)
                }
                HStack(alignment: .bottom, spacing: Theme.Space.s12) {
                    Entry(title: w.promoCode, text: $promo, kind: .promo)
                    GhostButton(title: appliedPromo.isEmpty || appliedPromo != promo.trimmed ? w.apply : w.applied) {
                        promoError = ""
                        appliedPromo = promo.trimmed
                    }
                    .fixedSize()
                }
                if !promoError.isEmpty { Note(text: promoError, bad: true) }
                summary
                if !error.isEmpty { Note(text: error, bad: true) }
                PrimaryButton(title: app.text(.buy), loading: busy, action: pay)
                TextButton(title: app.text(.cancel)) { buying = false }
                    .frame(maxWidth: .infinity)
            }
            .padding(Theme.Space.s22)
        }
        .presentationDetents([.large])
        .task(id: "\(amount)|\(appliedPromo)") { await requote() }
    }

    @ViewBuilder
    private var summary: some View {
        let count = Int(amount) ?? 0
        let fallback = Double(count) * (price?.finalPrice ?? 1)
        VStack(spacing: Theme.Space.s8) {
            if let quote, quote.discount > 0 || quote.promoDiscount > 0 {
                summaryRow(w.subtotal, lariLabel(quote.subtotal))
                if quote.discount > 0 { summaryRow(w.priceDiscount, "−" + lariLabel(quote.discount)) }
                if quote.promoDiscount > 0 { summaryRow(w.promoDiscount(quote.promoPercent), "−" + lariLabel(quote.promoDiscount)) }
            }
            HStack {
                Text(app.text(.toPay))
                    .textSecondary()
                    .foregroundStyle(Theme.muted)
                Spacer()
                Text(lariLabel(quote?.total ?? fallback))
                    .textHero()
                    .foregroundStyle(Theme.ink)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func summaryRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .textSecondary()
                .foregroundStyle(Theme.muted)
            Spacer()
            Text(value)
                .textBodyStrong()
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
        }
        .accessibilityElement(children: .combine)
    }

    private var activateSheet: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s16) {
            Text(w.activatePromo)
                .textHero()
                .foregroundStyle(Theme.ink)
            Text(w.activatePromoHint)
                .textSecondary()
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            Entry(title: w.promoCode, text: $activateCode, kind: .promo)
            if !activateError.isEmpty { Note(text: activateError, bad: true) }
            PrimaryButton(title: w.activate, loading: activateBusy, action: activate)
            TextButton(title: app.text(.cancel)) { activating = false }
                .frame(maxWidth: .infinity)
        }
        .padding(Theme.Space.s22)
        .presentationDetents([.medium])
    }

    private func requote() async {
        guard let count = Int(amount), count >= 1 else {
            quote = nil
            return
        }
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        do {
            quote = try await app.quotePoints(count, promo: appliedPromo)
            promoError = ""
        } catch {
            guard !Task.isCancelled else { return }
            if appliedPromo.isEmpty {
                quote = nil
            } else {
                promoError = app.describe(error)
                appliedPromo = ""
            }
        }
    }

    private func activate() {
        let code = activateCode.trimmed
        guard !code.isEmpty else {
            activateError = w.promoCode
            return
        }
        activateBusy = true
        Task {
            defer { activateBusy = false }
            do {
                let result = try await app.activatePromo(code)
                activating = false
                if result.isDiscount {
                    promo = result.code
                    appliedPromo = result.code
                    notice = result.message.isEmpty ? w.promoForPurchase(result.value) : result.message
                    buying = true
                } else {
                    notice = result.message.isEmpty ? w.promoPointsAdded(result.value) : result.message
                    await reload()
                }
            } catch {
                activateError = app.describe(error)
            }
        }
    }

    private func reload() async {
        await app.reloadMe()
        link = (try? await app.referralLink()) ?? link
        price = (try? await app.loadPointsPrice()) ?? price
        do {
            rows = try await app.loadTransactions().sorted { $0.created > $1.created }
            people = try await app.loadReferrals()
            error = ""
        } catch {
            self.error = app.describe(error)
        }
    }

    private func pay() {
        guard let count = Int(amount), count >= (price?.min ?? 1), count <= (price?.max ?? Int.max) else {
            error = price.map { w.pointsRange($0.min, $0.max) } ?? app.text(.choose)
            return
        }
        busy = true
        Task {
            defer { busy = false }
            do {
                let url = try await app.buyPoints(count, promo: appliedPromo)
                buying = false
                checkout = CheckoutPage(url: url)
            } catch {
                self.error = app.describe(error)
            }
        }
    }

    private func stamp(_ raw: String) -> String {
        // `created_at` comes in UTC; the day and the time are shown in Tbilisi time, like every other date.
        if let moment = ServiceDay.moment(raw) {
            return "\(ServiceDay.spoken(moment, lang: app.lang)) · \(ServiceDay.clock(moment))"
        }
        let day = spokenDate(raw, lang: app.lang)
        guard let time = raw.split(separator: "T").dropFirst().first else { return day }
        let clock = clockLabel(String(time))
        return clock.isEmpty ? day : "\(day) · \(clock)"
    }
}
