import SwiftUI

struct PackageDetailView: View {
    let plan: PackagePlan
    var onQR: () -> Void = {}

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
        .navigationTitle("ჩემი პაკეტი")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s6) {
            if case .unlimited = plan.kind {
                HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s8) {
                    InfinityMark(color: Theme.ink, size: 44)
                    Text("ულიმიტო")
                        .textLargeTitle()
                        .foregroundStyle(Theme.ink)
                }
            } else {
                Text("დარჩენილია \(plan.left) რეცხვა")
                    .textLargeTitle()
                    .foregroundStyle(Theme.ink)
                Text("\(plan.total)-დან")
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
        let when = spokenDate(plan.end)
        if plate.isEmpty { return "მოქმედებს \(when)-მდე" }
        return "\(plate) · მოქმედებს \(when)-მდე"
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
                    Text("პაკეტის ვადა")
                        .textBadge()
                        .foregroundStyle(Theme.muted)
                    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s6) {
                        Text("\(plan.daysLeft)")
                            .textDisplay()
                        Text("დღე დარჩა")
                            .textHero()
                    }
                    .foregroundStyle(Theme.ink)
                }
            }
            .padding(Theme.Space.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()

            SectionHeader(title: "ისტორია")
            historyList
            renewRow
        }
    }

    private var unlimitedBody: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s16) {
            if let saved = plan.monthSaved {
                savingsCard(saved)
            }
            SectionHeader(title: "როგორ მუშაობს")
            howItWorks
            if let full = plan.fullPrice, let paid = plan.paidPrice {
                Text("მაგ.: სრული რეცხვა \(full) ₾ → \(paid) ₾")
                    .appFont(.callout)
                    .foregroundStyle(Theme.muted)
            }
            SectionHeader(title: "ისტორია")
            historyList
        }
    }

    private func savingsCard(_ saved: Int) -> some View {
        let percent = plan.discountPercent ?? 0
        let washes = plan.washesThisMonth ?? 0
        return VStack(alignment: .leading, spacing: Theme.Space.s6) {
            Text("ამ თვეში დაზოგე")
                .textBadge()
                .foregroundStyle(Theme.onNavyMuted)
            Text("\(saved) ₾")
                .textDisplay()
                .foregroundStyle(Theme.surface)
            Text("\(washes) რეცხვა · −\(percent)% თითოეულზე")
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
                title: "რეცხვების რაოდენობა",
                subtitle: "შეუზღუდავი გარეშე, ვადის ბოლომდე",
                showsChevron: false,
                showsDivider: true
            )
            ListRow(
                icon: "star",
                title: "−\(percent)% ყველა რეცხვაზე",
                subtitle: "ფასდაკლება ავტომატურად აქტიურდება გადახდისას",
                showsChevron: false,
                showsDivider: true
            )
            ListRow(
                icon: "calendar",
                title: "ვადა",
                subtitle: "\(plan.daysLeft) დღე დარჩა · \(spokenDate(plan.end))",
                showsChevron: false
            )
        }
    }

    @ViewBuilder
    private var historyList: some View {
        // TODO: wash history is not in the API. Rows below are preview data only.
        if plan.history.isEmpty {
            Text("ისტორია ჯერ არ არის")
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

    private var renewRow: some View {
        // Read-only: there is no API to change `renewal` yet, so a switch here would lie to the user.
        HStack(spacing: Theme.Space.s12) {
            Text("ავტოგანახლება")
                .textBodyStrong()
                .foregroundStyle(Theme.ink)
            Spacer(minLength: Theme.Space.s8)
            Tag(text: plan.renewal ? "ჩართულია" : "გამორთულია", kind: plan.renewal ? .ok : .neutral)
        }
        .padding(.horizontal, Theme.Space.s16)
        .frame(minHeight: Theme.Space.row)
        .card(Theme.Radius.list)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Package count") {
    NavigationStack {
        PackageDetailView(plan: .previewCount())
    }
    .preferredColorScheme(.light)
}

#Preview("Package unlimited") {
    NavigationStack {
        PackageDetailView(plan: .previewUnlimited())
    }
    .preferredColorScheme(.light)
}
