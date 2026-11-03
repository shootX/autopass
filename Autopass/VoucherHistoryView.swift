import SwiftUI
import UIKit

/// "My vouchers": active vouchers with their codes, and the used or withdrawn ones as history.
struct VoucherHistoryView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @State private var records: [VoucherRecord] = []
    @State private var loaded = false
    @State private var showHistory = false
    @State private var error = ""

    private var w: Words { Words(lang: lang) }
    private var active: [VoucherRecord] { records.filter { $0.status == .active } }
    private var past: [VoucherRecord] { records.filter { $0.status != .active } }

    var body: some View {
        VStack(spacing: 0) {
            ShopTopBar(title: app.text(.myVouchers))
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.s12) {
                    HStack(spacing: Theme.Space.s8) {
                        Chip(title: "\(w.activeVouchers) · \(active.count)", selected: !showHistory) { showHistory = false }
                        Chip(title: "\(app.text(.history)) · \(past.count)", selected: showHistory) { showHistory = true }
                    }
                    if !error.isEmpty { Note(text: error, bad: true) }
                    let list = showHistory ? past : active
                    if !loaded {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding(.top, 32)
                    } else if list.isEmpty {
                        EmptyState(
                            icon: "ticket",
                            title: showHistory ? w.noVoucherHistory : w.noActiveVouchers
                        )
                        .padding(.top, 24)
                    } else {
                        ForEach(list) { item in
                            VoucherRecordCard(item: item)
                        }
                    }
                }
                .padding(Theme.Space.s16)
                .padding(.bottom, Theme.Space.s8)
            }
            .refreshable { await load() }
        }
        .background(Theme.foam)
        .toolbar(.hidden, for: .navigationBar)
        .task { await load() }
    }

    private func load() async {
        do {
            records = try await app.loadVoucherHistory()
            error = ""
        } catch {
            self.error = app.describe(error)
        }
        loaded = true
    }
}

private struct VoucherRecordCard: View {
    @Environment(\.appLanguage) private var lang
    let item: VoucherRecord
    @State private var copied = false

    private var w: Words { Words(lang: lang) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s12) {
            HStack(alignment: .top, spacing: Theme.Space.s12) {
                ShopPhoto(url: item.photo, height: 64, icon: "tag")
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .saturation(item.status == .active ? 1 : 0)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name)
                        .appFont(size: 16, weight: .semibold)
                        .foregroundStyle(Theme.navy)
                        .lineLimit(2)
                    if !place.isEmpty {
                        Text(place)
                            .appFont(size: 13)
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)
                    }
                    HStack(spacing: 6) {
                        Tag(text: statusText, kind: statusKind)
                        if item.percent > 0 { Tag(text: "-\(item.percent)%", kind: .accent) }
                    }
                }
                Spacer(minLength: 0)
            }
            VStack(alignment: .leading, spacing: 2) {
                if !item.bought.isEmpty {
                    Text(w.boughtOn(stamp(item.bought)))
                }
                if !item.used.isEmpty {
                    Text(w.usedOn(stamp(item.used)))
                }
            }
            .appFont(size: 13)
            .foregroundStyle(Theme.ink2)
            if item.status == .active, !item.code.isEmpty { codeRow }
        }
        .padding(Theme.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card))
        .hairline(Theme.Radius.card)
        .sh1()
    }

    private var codeRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(w.showCodeToPartner)
                    .appFont(size: 12)
                    .foregroundStyle(Theme.muted)
                Text(voucherCode(item.code))
                    .appFont(size: 18, weight: .bold)
                    .foregroundStyle(Theme.navy)
            }
            Spacer()
            Button {
                UIPasteboard.general.string = item.code
                copied = true
            } label: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .appFont(size: 16, weight: .semibold)
                    .foregroundStyle(Theme.navy)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Copy.text(lang, .copied))
        }
        .padding(.horizontal, Theme.Space.s12)
        .padding(.vertical, Theme.Space.s4)
        .background(Theme.sageTint, in: RoundedRectangle(cornerRadius: 12))
    }

    private var place: String {
        [item.partner, item.category].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var statusText: String {
        switch item.status {
        case .active: w.voucherActive
        case .used: w.voucherUsed
        case .expired: w.voucherExpired
        case .unavailable: w.voucherUnavailable
        }
    }

    private var statusKind: Tag.Kind {
        switch item.status {
        case .active: .ok
        case .used: .neutral
        case .expired, .unavailable: .bad
        }
    }

    private func stamp(_ raw: String) -> String {
        let day = spokenDate(raw, lang: lang)
        guard let time = raw.split(separator: "T").dropFirst().first else { return day }
        let clock = clockLabel(String(time))
        return clock.isEmpty ? day : "\(day) · \(clock)"
    }
}
