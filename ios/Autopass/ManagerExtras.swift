import SwiftUI

/// What a manager can do with one booking: confirm, cancel, mark done, or move it.
struct VisitActionsSheet: View {
    let visit: Visit
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @Environment(\.dismiss) private var dismiss
    @State private var moving = false
    @State private var when = Date()
    @State private var busy = false
    @State private var error = ""

    private var w: Words { Words(lang: lang) }
    /// Cancelled, done and expired bookings are closed; nothing more to change.
    private var closed: Bool { [2, 3, 4].contains(visit.status) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.s16) {
                VStack(alignment: .leading, spacing: Theme.Space.s4) {
                    Text([spokenDate(visit.date, lang: lang), visit.time].filter { !$0.isEmpty }.joined(separator: " · "))
                        .textHero()
                        .foregroundStyle(Theme.ink)
                    Text([displayPlate(visit.plate), visit.person, visit.service].filter { !$0.isEmpty }.joined(separator: " · "))
                        .textSecondary()
                        .foregroundStyle(Theme.ink2)
                    Tag(text: app.statusText(visit.status), kind: visitStatusKind(visit.status))
                        .padding(.top, Theme.Space.s4)
                }
                if !error.isEmpty { Note(text: error, bad: true) }
                if closed {
                    Text(w.visitClosed)
                        .textSecondary()
                        .foregroundStyle(Theme.muted)
                } else if moving {
                    DatePicker(w.newTime, selection: $when, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                        .datePickerStyle(.graphical)
                        .tint(Theme.navy)
                    PrimaryButton(title: w.moveVisit, loading: busy, action: move)
                    TextButton(title: app.text(.cancel)) { moving = false }
                        .frame(maxWidth: .infinity)
                } else {
                    if visit.status != 1 {
                        PrimaryButton(title: w.confirmVisit, icon: "checkmark", loading: busy) { set(1) }
                    }
                    GhostButton(title: w.completeVisit) { set(3) }
                    GhostButton(title: w.moveVisit) {
                        when = start
                        moving = true
                    }
                    TextButton(title: w.cancelVisit) { set(2) }
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(Theme.Space.s22)
        }
        .presentationDetents(moving ? [.large] : [.medium, .large])
    }

    private var start: Date {
        let day = ServiceDay.date(visit.date) ?? Date()
        let parts = visit.time.split(separator: ":").compactMap { Int($0) }
        let at = ServiceDay.calendar.date(bySettingHour: parts.first ?? 10, minute: parts.count > 1 ? parts[1] : 0, second: 0, of: day) ?? day
        return max(at, Date())
    }

    private func set(_ status: Int) {
        run { try await app.updateVisit(visit.id, status: status) }
    }

    private func move() {
        let calendar = ServiceDay.calendar
        let parts = calendar.dateComponents([.hour, .minute], from: when)
        let time = String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
        run { try await app.updateVisit(visit.id, date: ServiceDay.string(when), time: time) }
    }

    private func run(_ work: @escaping () async throws -> Void) {
        // Only Confirm shows the spinner; Done, Cancel and Move must not send a second, contradicting change.
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await work()
                dismiss()
            } catch {
                self.error = app.describe(error)
            }
        }
    }
}

/// Bookings at the manager's branch over a period, with a count per status, and the washes approved by QR.
struct ManagerStatsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @State private var from = ServiceDay.calendar.date(byAdding: .day, value: -30, to: ServiceDay.today) ?? ServiceDay.today
    @State private var to = ServiceDay.today
    @State private var report: ManagerReport?
    @State private var error = ""

    private var w: Words { Words(lang: lang) }

    private static let order = ["completed", "confirmed", "pending", "rescheduled", "cancelled", "expired"]

    var body: some View {
        Screen {
            if let report, !report.branch.isEmpty {
                Text(report.branch)
                    .textBodyStrong()
                    .foregroundStyle(Theme.ink2)
            }
            VStack(spacing: 0) {
                DatePicker(w.from, selection: $from, in: ...to, displayedComponents: .date)
                    .padding(.horizontal, Theme.Space.s16)
                    .frame(minHeight: Theme.Space.row)
                Rectangle().fill(Theme.hairline).frame(height: 1).padding(.leading, Theme.Space.s16)
                DatePicker(w.to, selection: $to, in: from..., displayedComponents: .date)
                    .padding(.horizontal, Theme.Space.s16)
                    .frame(minHeight: Theme.Space.row)
            }
            .tint(Theme.navy)
            .card(Theme.Radius.list)
            if !error.isEmpty { Note(text: error, bad: true) }
            if let report {
                totals(report)
                if !report.qrWashes.isEmpty {
                    SectionHeader(title: w.qrWashes)
                        .padding(.top, Theme.Space.s8)
                    ListGroup {
                        ForEach(Array(report.qrWashes.enumerated()), id: \.element.id) { index, wash in
                            qrRow(wash, divider: index < report.qrWashes.count - 1)
                        }
                    }
                }
                if !report.rows.isEmpty {
                    SectionHeader(title: w.bookings)
                        .padding(.top, Theme.Space.s8)
                    ListGroup {
                        ForEach(Array(report.rows.enumerated()), id: \.element.id) { index, row in
                            reportRow(row, divider: index < report.rows.count - 1)
                        }
                    }
                }
            } else if error.isEmpty {
                ProgressView().frame(maxWidth: .infinity).padding(.top, Theme.Space.s28)
            }
        }
        .navigationTitle(w.stats)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task(id: "\(ServiceDay.string(from))|\(ServiceDay.string(to))") { await load() }
    }

    private func totals(_ report: ManagerReport) -> some View {
        let counts = Dictionary(grouping: report.rows, by: \.status).mapValues(\.count)
        let columns = [GridItem(.flexible(), spacing: Theme.Space.s12), GridItem(.flexible(), spacing: Theme.Space.s12)]
        return LazyVGrid(columns: columns, spacing: Theme.Space.s12) {
            // Walk-ins included: what the branch really washed.
            tile(w.qrWashes, report.qrTotal)
            tile(w.allBookings, report.total)
            ForEach(Self.order.filter { counts[$0] != nil }, id: \.self) { status in
                tile(app.statusText(Self.code(status)), counts[status] ?? 0)
            }
        }
    }

    private func tile(_ title: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s4) {
            Text(title)
                .textBadge()
                .foregroundStyle(Theme.muted)
            Text("\(value)")
                .textDisplay()
                .foregroundStyle(Theme.ink)
        }
        .padding(Theme.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .accessibilityElement(children: .combine)
    }

    private func qrRow(_ wash: ManagerQrWash, divider: Bool) -> some View {
        HStack(alignment: .center, spacing: Theme.Space.s12) {
            VStack(alignment: .leading, spacing: 2) {
                Text([wash.date, wash.time, displayPlate(wash.plate)].filter { !$0.isEmpty }.joined(separator: " · "))
                    .textBodyStrong()
                    .foregroundStyle(Theme.ink)
                if !wash.client.isEmpty {
                    Text(wash.client)
                        .textSecondary()
                        .foregroundStyle(Theme.ink2)
                }
            }
            Spacer(minLength: Theme.Space.s8)
            Tag(text: wash.corporate ? w.companyCar : (wash.walkIn ? w.walkIn : w.booked), kind: wash.corporate ? .accent : .neutral)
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

    private func reportRow(_ row: ManagerReportRow, divider: Bool) -> some View {
        HStack(alignment: .center, spacing: Theme.Space.s12) {
            VStack(alignment: .leading, spacing: 2) {
                Text([row.date, row.time, displayPlate(row.plate)].filter { !$0.isEmpty }.joined(separator: " · "))
                    .textBodyStrong()
                    .foregroundStyle(Theme.ink)
                let detail = [row.client, row.car].filter { !$0.isEmpty }.joined(separator: " · ")
                if !detail.isEmpty {
                    Text(detail)
                        .textSecondary()
                        .foregroundStyle(Theme.ink2)
                }
            }
            Spacer(minLength: Theme.Space.s8)
            Tag(text: app.statusText(Self.code(row.status)), kind: visitStatusKind(Self.code(row.status)))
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

    private static func code(_ status: String) -> Int {
        switch status {
        case "confirmed": return 1
        case "cancelled": return 2
        case "completed": return 3
        case "expired": return 4
        case "rescheduled": return 5
        default: return 0
        }
    }

    private func load() async {
        do {
            report = try await app.loadManagerReport(from: ServiceDay.string(from), to: ServiceDay.string(to))
            error = ""
        } catch {
            self.error = app.describe(error)
        }
    }
}
