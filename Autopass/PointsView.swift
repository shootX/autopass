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

    private var w: Words { Words(lang: app.lang) }

    var body: some View {
        Screen {
            balance
            PrimaryButton(title: app.text(.buyPoints), action: { buying = true })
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
        .fullScreenCover(item: $checkout) { page in
            InAppCheckout(url: page.url) {
                checkout = nil
                Task { await reload() }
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

    private var buySheet: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s16) {
            Text(app.text(.buyPoints))
                .textHero()
                .foregroundStyle(Theme.ink)
            Entry(title: app.text(.amount), text: $amount, kind: .number)
            HStack {
                Text(app.text(.toPay))
                    .textSecondary()
                    .foregroundStyle(Theme.muted)
                Spacer()
                Text(lariLabel(Double(Int(amount) ?? 0)))
                    .textHero()
                    .foregroundStyle(Theme.ink)
            }
            if !error.isEmpty { Note(text: error, bad: true) }
            PrimaryButton(title: app.text(.buy), loading: busy, action: pay)
            TextButton(title: app.text(.cancel)) { buying = false }
                .frame(maxWidth: .infinity)
        }
        .padding(Theme.Space.s22)
        .presentationDetents([.medium])
    }

    private func reload() async {
        await app.reloadMe()
        link = (try? await app.referralLink()) ?? link
        do {
            rows = try await app.loadTransactions().sorted { $0.created > $1.created }
            people = try await app.loadReferrals()
            error = ""
        } catch {
            self.error = app.describe(error)
        }
    }

    private func pay() {
        guard let count = Int(amount), count >= 1 else {
            error = app.text(.choose)
            return
        }
        busy = true
        Task {
            defer { busy = false }
            do {
                let url = try await app.buyPoints(count)
                buying = false
                checkout = CheckoutPage(url: url)
            } catch {
                self.error = app.describe(error)
            }
        }
    }

    private func stamp(_ raw: String) -> String {
        let day = spokenDate(raw, lang: app.lang)
        guard let time = raw.split(separator: "T").dropFirst().first else { return day }
        let clock = clockLabel(String(time))
        return clock.isEmpty ? day : "\(day) · \(clock)"
    }
}
