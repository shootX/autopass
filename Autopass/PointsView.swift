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

    var body: some View {
        Screen {
            balance
            if !notice.isEmpty { Note(text: notice) }
            if !error.isEmpty { Note(text: error, bad: true) }
            PrimaryButton(title: app.text(.buyPoints), action: { buying = true })
            referrals
            history
        }
        .navigationTitle(app.text(.myPoints))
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
        VStack(alignment: .leading, spacing: 6) {
            Text(app.text(.points))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.panelMuted)
            Text("\(app.user?.spendable ?? 0)")
                .font(.system(size: 34, weight: .heavy))
                .foregroundStyle(.white)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
        .background(Theme.ink)
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }

    private var referrals: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(app.text(.referrals)).font(.system(size: 18, weight: .heavy))
            Card {
                Text("\(app.user?.referralsCount ?? people.count)")
                    .font(.system(size: 28, weight: .heavy))
                Text(app.text(.people)).foregroundStyle(Theme.muted)
            }
            Text(app.text(.how)).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.muted)
            Text(app.text(.refShare))
            Text(app.text(.refEarn))
            Text(app.text(.pointSwap))
            if !link.isEmpty {
                Text(app.text(.yourLink)).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.muted)
                Text(link).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.forest)
                HStack(spacing: 16) {
                    Button(app.text(.copyLink)) { UIPasteboard.general.string = link; notice = app.text(.copied) }
                        .buttonStyle(.plain)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.forest)
                    if let url = URL(string: link) {
                        ShareLink(item: url) { Text(app.text(.share)).font(.system(size: 15, weight: .bold)) }
                    }
                }
            }
            ForEach(people) { person in
                Text(person.name).font(.system(size: 15, weight: .bold))
            }
        }
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(app.text(.history)).font(.system(size: 18, weight: .heavy)).padding(.top, 8)
            Text(app.text(.pointBuy)).foregroundStyle(Theme.muted)
            Text(app.text(.pointRefer)).foregroundStyle(Theme.muted)
            if rows.isEmpty { Note(text: app.text(.noHistory)) }
            ForEach(rows) { row in
                Card {
                    Text(row.comment.isEmpty ? app.text(.points) : row.comment)
                        .font(.system(size: 16, weight: .bold))
                    Text(stamp(row.created)).foregroundStyle(Theme.muted)
                    Text(row.points > 0 ? "+\(row.points)" : "\(row.points)")
                        .font(.system(size: 18, weight: .heavy))
                        .foregroundStyle(row.points < 0 ? Theme.danger : Theme.forest)
                }
            }
        }
    }

    private var buySheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(app.text(.buyPoints)).font(.system(size: 20, weight: .bold))
            Entry(title: app.text(.amount), text: $amount, kind: .number)
            HStack {
                Text(app.text(.toPay)).foregroundStyle(Theme.muted)
                Spacer()
                Text("₾ \(Int(amount) ?? 0)").font(.system(size: 18, weight: .heavy))
            }
            if !error.isEmpty { Note(text: error, bad: true) }
            PrimaryButton(title: app.text(.buy), loading: busy, action: pay)
            Button(app.text(.cancel)) { buying = false }.foregroundStyle(Theme.forest)
        }
        .padding(24)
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
        let day = dayLabel(raw)
        guard let time = raw.split(separator: "T").dropFirst().first else { return day }
        let clock = clockLabel(String(time))
        return clock.isEmpty ? day : "\(day) · \(clock)"
    }
}
