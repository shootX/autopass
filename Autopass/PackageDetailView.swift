import SwiftUI

struct PackageDetailView: View {
    let plan: PackagePlan
    var onQR: () -> Void = {}
    @Environment(\.appLanguage) private var lang
    @Environment(AppModel.self) private var app
    @State private var renewal: Bool?
    @State private var renewalBusy = false
    @State private var renewalError = ""
    private var w: Words { Words(lang: lang) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.s16) {
                header
                if case .unlimited = plan.kind {
                    unlimitedBody
                } else {
                    countBody
                }
                if !plan.blocksQR {
                    QRButton(action: onQR)
                }
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.top, Theme.Space.s8)
            .padding(.bottom, Theme.Space.s16)
        }
        .background(Theme.background)
        .navigationTitle(w.pick("ჩემი პაკეტი", "My package", "Мой пакет"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s6) {
            if case .unlimited = plan.kind {
                HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s8) {
                    InfinityMark(color: Theme.ink, size: 44)
                    Text(w.unlimited)
                        .textLargeTitle()
                        .foregroundStyle(Theme.ink)
                }
            } else {
                Text(w.washesLeft(plan.left))
                    .textLargeTitle()
                    .foregroundStyle(Theme.ink)
                Text(w.ofTotal(plan.total))
                    .textSecondary()
                    .foregroundStyle(Theme.muted)
            }
            Text(subtitle)
                .textSecondary()
                .foregroundStyle(Theme.muted)
        }
    }

    private var subtitle: String {
        let plate = displayPlate(plan.plate)
        let when = w.validUntil(spokenDate(plan.end, lang: lang))
        if plate.isEmpty { return when }
        return "\(plate) · \(when)"
    }

    private var countBody: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s16) {
            HStack(alignment: .center, spacing: Theme.Space.s16) {
                SegmentedRing(
                    left: plan.left,
                    total: max(plan.total, 1),
                    remainingColor: Theme.navy,
                    usedColor: Theme.ringTrack,
                    labelColor: Theme.ink,
                    captionColor: Theme.muted
                )
                VStack(alignment: .leading, spacing: Theme.Space.s4) {
                    Text(w.key(.packageEnds))
                        .textBadge()
                        .foregroundStyle(Theme.muted)
                    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s6) {
                        Text("\(plan.daysLeft)")
                            .textDisplay()
                        Text(w.dayLeftUnit(plan.daysLeft))
                            .textHero()
                    }
                    .foregroundStyle(Theme.ink)
                }
            }
            .padding(Theme.Space.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()

            SectionHeader(title: w.key(.history))
            historyList
            renewRow
        }
    }

    private var unlimitedBody: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s16) {
            if let saved = plan.monthSaved {
                savingsCard(saved)
            }
            SectionHeader(title: w.key(.how))
            howItWorks
            if let full = plan.fullPrice, let paid = plan.paidPrice {
                Text(w.pick("სრული რეცხვა \(lariLabel(full)) → \(lariLabel(paid))", "Full wash \(lariLabel(full)) → \(lariLabel(paid))", "Полная мойка \(lariLabel(full)) → \(lariLabel(paid))"))
                    .appFont(.callout)
                    .foregroundStyle(Theme.muted)
            }
            SectionHeader(title: w.key(.history))
            historyList
            if plan.renewalAvailable { renewRow }
        }
    }

    private func savingsCard(_ saved: Double) -> some View {
        let percent = plan.discountPercent ?? 0
        let washes = plan.washesThisMonth ?? 0
        return VStack(alignment: .leading, spacing: Theme.Space.s6) {
            Text(w.pick("ამ პაკეტით დაზოგე", "Saved with this package", "Сэкономлено с этим пакетом"))
                .textBadge()
                .foregroundStyle(Theme.onNavyMuted)
            Text(lariLabel(saved))
                .textDisplay()
                .foregroundStyle(Theme.surface)
            Text(w.pick("\(washes) რეცხვა · −\(percent)% თითოეულზე", "\(w.washes(washes)) · −\(percent)% each", "\(w.washes(washes)) · −\(percent)% на каждую"))
                .textBadge()
                .foregroundStyle(Theme.onNavyMuted)
        }
        .padding(Theme.Space.s22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            HeroBackground().clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card))
        }
        .floating()
    }

    private var howItWorks: some View {
        let percent = plan.discountPercent ?? 0
        return ListGroup {
            ListRow(
                icon: "drop",
                title: w.pick("რეცხვების რაოდენობა", "Number of washes", "Количество моек"),
                subtitle: w.pick("შეუზღუდავი, ვადის ბოლომდე", "No limit until the end date", "Без ограничений до конца срока"),
                showsChevron: false,
                showsDivider: true
            )
            ListRow(
                icon: "star",
                title: w.discountAll(percent),
                subtitle: w.pick("ფასდაკლება ავტომატურად აქტიურდება გადახდისას", "The discount applies automatically at payment", "Скидка применяется автоматически при оплате"),
                showsChevron: false,
                showsDivider: true
            )
            ListRow(
                icon: "calendar",
                title: w.pick("ვადა", "Term", "Срок"),
                subtitle: "\(w.daysLeft(plan.daysLeft)) · \(spokenDate(plan.end, lang: lang))",
                showsChevron: false
            )
        }
    }

    @ViewBuilder
    private var historyList: some View {
        // TODO: wash history is not in the API. Rows below are preview data only.
        if plan.history.isEmpty {
            Text(w.pick("ისტორია ჯერ არ არის", "No history yet", "Истории пока нет"))
                .textSecondary()
                .foregroundStyle(Theme.muted)
        } else {
            ListGroup {
                ForEach(Array(plan.history.enumerated()), id: \.element.id) { index, item in
                    historyRow(item, divider: index < plan.history.count - 1)
                }
            }
        }
    }

    private func historyRow(_ item: WashHistoryItem, divider: Bool) -> some View {
        HStack(alignment: .center, spacing: Theme.Space.s12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .textBodyStrong()
                    .foregroundStyle(Theme.ink)
                Text(item.date)
                    .textSecondary()
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: Theme.Space.s8)
            if let paid = item.paid {
                Text("\(paid) ₾")
                    .textBodyStrong()
                    .foregroundStyle(Theme.ink)
            }
            if let saved = item.saved {
                Text("−\(saved) ₾")
                    .textBodyStrong()
                    .foregroundStyle(Theme.success)
            }
        }
        .padding(.horizontal, Theme.Space.s16)
        .frame(minHeight: Theme.Space.row)
        .overlay(alignment: .bottom) {
            if divider {
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)
                    .padding(.leading, Theme.Space.s16)
            }
        }
    }

    @ViewBuilder
    private var renewRow: some View {
        let isOn = renewal ?? plan.renewal
        VStack(alignment: .leading, spacing: Theme.Space.s8) {
            if let id = plan.passID, plan.renewalAvailable {
                Toggle(isOn: Binding(get: { isOn }, set: { save(id, $0) })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(w.key(.renewal))
                            .textBodyStrong()
                            .foregroundStyle(Theme.ink)
                        Text(w.renewalSwitchHint)
                            .textSecondary()
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(Theme.navy)
                .disabled(renewalBusy)
                .padding(.horizontal, Theme.Space.s16)
                .padding(.vertical, Theme.Space.s12)
                .frame(minHeight: Theme.Space.row)
                .card(Theme.Radius.list)
            } else {
                HStack(spacing: Theme.Space.s12) {
                    Text(w.key(.renewal))
                        .textBodyStrong()
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: Theme.Space.s8)
                    Tag(text: isOn ? w.on : w.off, kind: isOn ? .ok : .neutral)
                }
                .padding(.horizontal, Theme.Space.s16)
                .frame(minHeight: Theme.Space.row)
                .card(Theme.Radius.list)
                .accessibilityElement(children: .combine)
            }
            if !renewalError.isEmpty { Note(text: renewalError, bad: true) }
        }
    }

    private func save(_ id: Int, _ on: Bool) {
        let before = renewal ?? plan.renewal
        renewal = on
        renewalBusy = true
        renewalError = ""
        Task {
            defer { renewalBusy = false }
            do {
                renewal = try await app.setRenewal(passID: id, on: on)
            } catch {
                renewal = before
                renewalError = app.describe(error)
            }
        }
    }
}

#Preview("Package count") {
    NavigationStack {
        PackageDetailView(plan: .previewCount())
    }
    .environment(AppModel())
    .preferredColorScheme(.light)
}

#Preview("Package unlimited") {
    NavigationStack {
        PackageDetailView(plan: .previewUnlimited())
    }
    .environment(AppModel())
    .preferredColorScheme(.light)
}
