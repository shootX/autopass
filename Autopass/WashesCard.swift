import SwiftUI

struct WashesCard: View {
    let plan: PackagePlan
    var onDetails: (() -> Void)? = nil

    var body: some View {
        Group {
            if plan.isExpired {
                expired
            } else if case .unlimited = plan.kind {
                unlimited
            } else if plan.usedUp {
                usedUp
            } else {
                count
            }
        }
    }

    private var count: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s16) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s8) {
                Text("დარჩენილია \(plan.left) რეცხვა")
                    .textHero()
                    .foregroundStyle(Theme.surface)
                Spacer(minLength: Theme.Space.s8)
                Text("\(plan.total)-დან")
                    .textBadge()
                    .foregroundStyle(Theme.onNavyMuted)
            }
            HStack(alignment: .center, spacing: Theme.Space.s16) {
                SegmentedRing(left: plan.left, total: plan.total)
                expiryColumn(onNavy: true, tag: plan.renewal ? "ავტოგანახლება" : nil, tagKind: .accent)
            }
        }
        .padding(Theme.Space.s22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            HeroBackground().clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card))
        }
        .floating()
    }

    private var usedUp: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s16) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s8) {
                Text("დარჩენილია 0 რეცხვა")
                    .textHero()
                    .foregroundStyle(Theme.surface)
                Spacer(minLength: Theme.Space.s8)
                Text("\(plan.total)-დან")
                    .textBadge()
                    .foregroundStyle(Theme.onNavyMuted)
            }
            HStack(alignment: .center, spacing: Theme.Space.s16) {
                SegmentedRing(left: 0, total: max(plan.total, 1))
                expiryColumn(onNavy: true, tag: "რეცხვა ამოიწურა", tagKind: .bad)
            }
        }
        .padding(Theme.Space.s22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            HeroBackground().clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card))
        }
        .floating()
    }

    private var unlimited: some View {
        let percent = plan.discountPercent ?? 0
        return VStack(alignment: .leading, spacing: Theme.Space.s14) {
            HStack(alignment: .center, spacing: Theme.Space.s8) {
                Text("პაკეტი")
                    .textBadge()
                    .foregroundStyle(Theme.onNavyMuted)
                Spacer(minLength: Theme.Space.s8)
                Tag(text: "−\(percent)% ყველა რეცხვაზე", kind: .accent)
            }
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s8) {
                InfinityMark(color: Theme.surface)
                Text("ულიმიტო")
                    .textDisplay()
                    .foregroundStyle(Theme.surface)
            }
            .accessibilityLabel("ულიმიტო, ფასდაკლება \(percent) პროცენტი, \(plan.daysLeft) დღე დარჩა")
            Rectangle()
                .fill(Theme.surface.opacity(0.14))
                .frame(height: 1)
            HStack(alignment: .bottom, spacing: Theme.Space.s12) {
                VStack(alignment: .leading, spacing: Theme.Space.s4) {
                    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s6) {
                        Text("\(plan.daysLeft)")
                            .textDisplay()
                        Text("დღე დარჩა")
                            .textHero()
                    }
                    .foregroundStyle(Theme.surface)
                    Text(spokenDate(plan.end))
                        .textBadge()
                        .foregroundStyle(Theme.onNavyMuted)
                }
                Spacer(minLength: Theme.Space.s8)
                if let onDetails {
                    Button(action: onDetails) {
                        Text("დეტალები ›")
                            .textBadge()
                            .foregroundStyle(Theme.surface)
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(Theme.Space.s22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            HeroBackground().clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card))
        }
        .floating()
    }

    private var expired: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s16) {
            if case .unlimited(let percent) = plan.kind {
                HStack {
                    Text("პაკეტი")
                        .textBadge()
                        .foregroundStyle(Theme.muted)
                    Spacer()
                    Tag(text: "ვადაგასული", kind: .bad)
                }
                HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s8) {
                    InfinityMark(color: Theme.ink)
                    Text("ულიმიტო")
                        .textDisplay()
                        .foregroundStyle(Theme.ink)
                }
                Text("ვადა გაუვიდა \(spokenDate(plan.end)) · −\(percent)% აღარ მოქმედებს")
                    .textSecondary()
                    .foregroundStyle(Theme.muted)
            } else {
                HStack(alignment: .firstTextBaseline) {
                    Text("დარჩენილია 0 რეცხვა")
                        .textHero()
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(plan.total)-დან")
                        .textBadge()
                        .foregroundStyle(Theme.muted)
                }
                HStack(alignment: .center, spacing: Theme.Space.s16) {
                    SegmentedRing(
                        left: 0,
                        total: max(plan.total, 1),
                        remainingColor: Theme.danger,
                        usedColor: Theme.ringTrack,
                        labelColor: Theme.ink,
                        captionColor: Theme.muted
                    )
                    VStack(alignment: .leading, spacing: Theme.Space.s4) {
                        Text("პაკეტის ვადა")
                            .textBadge()
                            .foregroundStyle(Theme.muted)
                        Text("ვადაგასული")
                            .appFont(.title2, weight: .bold)
                            .foregroundStyle(Theme.danger)
                        Text(spokenDate(plan.end))
                            .textBadge()
                            .foregroundStyle(Theme.muted)
                    }
                }
            }
        }
        .padding(Theme.Space.s22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func expiryColumn(onNavy: Bool, tag: String?, tagKind: Tag.Kind) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s4) {
            Text("პაკეტის ვადა")
                .textBadge()
                .foregroundStyle(onNavy ? Theme.onNavyMuted : Theme.muted)
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s6) {
                Text("\(plan.daysLeft)")
                    .textDisplay()
                Text("დღე")
                    .textHero()
            }
            .foregroundStyle(onNavy ? Theme.surface : Theme.ink)
            Text(spokenDate(plan.end))
                .textBadge()
                .foregroundStyle(onNavy ? Theme.onNavyMuted : Theme.muted)
            if let tag {
                Tag(text: tag, kind: tagKind)
                    .padding(.top, Theme.Space.s4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CompactPlanCard: View {
    let plan: PackagePlan

    var body: some View {
        if case .unlimited(let percent) = plan.kind, !plan.isExpired {
            unlimited(percent)
        } else {
            count
        }
    }

    private var count: some View {
        HStack(alignment: .center, spacing: Theme.Space.s14) {
            SegmentedRing(
                left: plan.left,
                total: max(plan.total, 1),
                size: 84,
                lineWidth: 9,
                remainingColor: Theme.navy,
                usedColor: Theme.ringTrack,
                labelColor: Theme.ink,
                captionColor: Theme.muted
            )
            VStack(alignment: .leading, spacing: Theme.Space.s4) {
                Text("დარჩენილია \(plan.left) რეცხვა")
                    .textBodyStrong()
                    .foregroundStyle(Theme.ink)
                Text("\(plan.total)-დან · პაკეტის ვადა")
                    .textBadge()
                    .foregroundStyle(Theme.muted)
                HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s4) {
                    Text("\(plan.daysLeft)")
                        .textDisplay()
                    Text("დღე")
                        .textHero()
                }
                .foregroundStyle(Theme.ink)
            }
            Spacer(minLength: 0)
        }
        .padding(Theme.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func unlimited(_ percent: Int) -> some View {
        HStack(alignment: .center, spacing: Theme.Space.s12) {
            VStack(alignment: .leading, spacing: Theme.Space.s6) {
                HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s6) {
                    InfinityMark(color: Theme.surface, size: 34)
                    Text("ულიმიტო")
                        .textHero()
                        .foregroundStyle(Theme.surface)
                }
                Text("\(plan.daysLeft) დღე დარჩა · \(spokenDate(plan.end))")
                    .textBadge()
                    .foregroundStyle(Theme.onNavyMuted)
            }
            Spacer(minLength: Theme.Space.s8)
            Tag(text: "−\(percent)%", kind: .accent)
        }
        .padding(Theme.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            HeroBackground().clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card))
        }
        .floating()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("ულიმიტო, ფასდაკლება \(percent) პროცენტი, \(plan.daysLeft) დღე დარჩა")
    }
}

struct PlanNotice: View {
    enum Tone { case danger, warning }

    let tone: Tone
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s6) {
            Text(title)
                .textBodyStrong()
                .foregroundStyle(foreground)
            Text(message)
                .appFont(.callout)
                .foregroundStyle(foreground)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background, in: RoundedRectangle(cornerRadius: Theme.Radius.list))
    }

    private var foreground: Color {
        tone == .danger ? Theme.danger : Theme.warning
    }

    private var background: Color {
        tone == .danger ? Theme.dangerTint : Theme.warningTint
    }
}

struct InfinityMark: View {
    var color: Color
    var size: CGFloat = 56
    @ScaledMetric(relativeTo: .largeTitle) private var scaled: CGFloat = 56

    var body: some View {
        Text("∞")
            .appFont(size: max(13, scaled * size / 56), weight: .bold)
            .foregroundStyle(color)
    }
}
