import SwiftUI
import UIKit

private enum ShopColor {
    static let gold = Color(red: 247 / 255, green: 178 / 255, blue: 51 / 255)
    static let link = Theme.navy
    static let dot = Color(red: 197 / 255, green: 208 / 255, blue: 200 / 255)
}

private enum ShopLink: Hashable {
    case catalog(String)
    case offer(Int, String)
    case owned(Int)
    case ownedList(String)
}

struct ShopView: View {
    @Environment(AppModel.self) private var app
    @State private var error = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Text(app.text(.shop))
                    .appFont(size: 18, weight: .semibold)
                    .foregroundStyle(Theme.navy)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .padding(.bottom, 12)
                    .background(Color.white.ignoresSafeArea(edges: .top))
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        balance
                        categories
                        if !error.isEmpty { Note(text: error, bad: true) }
                        section(app.text(.discounts), kind: "voucher", items: app.vouchers, empty: app.text(.empty))
                        section(app.text(.giveaway), kind: "ticket", items: app.tickets, empty: app.text(.empty))
                        mineVouchers
                        mineTickets
                    }
                    .padding(16)
                    .padding(.bottom, Theme.Space.s8)
                }
                .refreshable { error = await app.loadShop() ?? "" }
            }
            .background(Theme.foam)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: ShopLink.self) { link in
                switch link {
                case .catalog(let kind):
                    ShopCatalogView(kind: kind)
                case .offer(let id, let kind):
                    ShopDetailView(productID: id, kind: kind)
                case .owned(let id):
                    ShopDetailView(productID: app.ownedVouchers.first { $0.id == id }?.voucherID ?? id, kind: "voucher", ownedID: id)
                case .ownedList(let kind):
                    ShopOwnedListView(kind: kind)
                }
            }
            .task { error = await app.loadShop() ?? "" }
        }
    }

    private var balance: some View {
        HStack(spacing: 8) {
            CoinMark(size: 32)
            Text(app.text(.balance))
                .appFont(size: 16)
                .foregroundStyle(ShopColor.gold)
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(shopAmount(app.user?.spendable ?? 0))
                    .appFont(size: 20, weight: .semibold)
                    .foregroundStyle(.white)
                Text(app.text(.coins))
                    .appFont(size: 13)
                    .foregroundStyle(ShopColor.gold)
            }
        }
        .padding(16)
        .background(Theme.navy)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: Theme.navy.opacity(0.12), radius: 8, y: 2)
    }

    private var categories: some View {
        HStack(spacing: 8) {
            category(app.text(.discounts), "percent", "voucher")
            category(app.text(.giveaway), "star.fill", "ticket")
        }
    }

    private func category(_ title: String, _ icon: String, _ kind: String) -> some View {
        NavigationLink(value: ShopLink.catalog(kind)) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: icon)
                        .appFont(size: 16, weight: .bold)
                        .foregroundStyle(Theme.navy)
                        .frame(width: 32, height: 32)
                        .background(Theme.sageTint)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    Text(title)
                        .appFont(size: 16)
                        .foregroundStyle(Theme.navy)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .appFont(size: 14, weight: .semibold)
                    .foregroundStyle(Theme.muted)
            }
            .padding(.leading, 16)
            .padding(.trailing, 12)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: Theme.navy.opacity(0.08), radius: 8, y: 1)
        }
        .buttonStyle(.plain)
    }

    private func section(_ title: String, kind: String, items: [ShopProduct], empty: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHead(title, kind: kind)
            if items.isEmpty {
                Text(empty)
                    .appFont(size: 14)
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else {
                ShopRail(items: items, perPage: 4) { item in
                    NavigationLink(value: ShopLink.offer(item.id, item.kind)) {
                        ShopOfferCard(item: item)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var mineVouchers: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHead(app.text(.myVouchers), link: .ownedList("voucher"))
            if app.ownedVouchers.isEmpty {
                Text(app.text(.noVouchers))
                    .appFont(size: 14)
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            } else {
                ShopRail(items: app.ownedVouchers, perPage: 2) { item in
                    NavigationLink(value: ShopLink.owned(item.id)) {
                        ShopOfferCard(
                            item: catalogVoucher(item) ?? placeholder(item),
                            code: item.code
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            NavigationLink(value: ShopLink.catalog("voucher")) {
                ShopMoreLabel(title: app.text(.buyMore), icon: "percent")
            }
            .buttonStyle(.plain)
        }
    }

    private var mineTickets: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHead(app.text(.myTickets), link: .ownedList("ticket"))
            if app.ownedTickets.isEmpty {
                Text(app.text(.noTickets))
                    .appFont(size: 14)
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            } else {
                ShopRail(items: app.ownedTickets, perPage: 2) { item in
                    NavigationLink(value: ShopLink.offer(item.id, "ticket")) {
                        ShopOfferCard(item: catalogTicket(item) ?? placeholder(item), ownedQty: item.qty)
                    }
                    .buttonStyle(.plain)
                }
            }
            NavigationLink(value: ShopLink.catalog("ticket")) {
                ShopMoreLabel(title: app.text(.joinGiveaway), icon: nil)
            }
            .buttonStyle(.plain)
        }
    }

    private func sectionHead(_ title: String, kind: String) -> some View {
        sectionHead(title, link: .catalog(kind))
    }

    private func sectionHead(_ title: String, link: ShopLink) -> some View {
        HStack {
            Text(title)
                .appFont(size: 20, weight: .semibold)
                .foregroundStyle(Theme.navy)
            Spacer()
            NavigationLink(value: link) {
                HStack(spacing: 6) {
                    Text(app.text(.all))
                        .appFont(size: 16)
                    Image(systemName: "chevron.right")
                        .appFont(size: 13, weight: .bold)
                }
                .foregroundStyle(ShopColor.link)
            }
            .buttonStyle(.plain)
        }
    }

    private func catalogVoucher(_ item: OwnedVoucher) -> ShopProduct? {
        app.vouchers.first { $0.id == item.voucherID }
    }

    private func catalogTicket(_ item: OwnedTicket) -> ShopProduct? {
        app.tickets.first { $0.id == item.id }
    }

    private func placeholder(_ item: OwnedVoucher) -> ShopProduct {
        ShopProduct(id: item.voucherID, name: item.name, price: 0, kind: "voucher", limit: 0, owned: 1, detail: "", category: "", badge: "", photo: item.photo, ends: "", terms: "", footer: "", map: "")
    }

    private func placeholder(_ item: OwnedTicket) -> ShopProduct {
        ShopProduct(id: item.id, name: item.name, price: 0, kind: "ticket", limit: 0, owned: item.qty, detail: "", category: "", badge: "", photo: item.photo, ends: "", terms: "", footer: "", map: "")
    }
}

private struct ShopCatalogView: View {
    @Environment(AppModel.self) private var app
    let kind: String

    private var items: [ShopProduct] { kind == "ticket" ? app.tickets : app.vouchers }

    var body: some View {
        VStack(spacing: 0) {
            ShopTopBar(title: kind == "ticket" ? app.text(.giveaway) : app.text(.discounts))
            ScrollView {
                if items.isEmpty {
                    Text(app.text(.empty))
                        .appFont(size: 14)
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 32)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(items) { item in
                            NavigationLink(value: ShopLink.offer(item.id, item.kind)) {
                                ShopOfferCard(item: item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                    .padding(.bottom, 40)
                }
            }
        }
        .background(Theme.foam)
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct ShopDetailView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let productID: Int
    let kind: String
    var ownedID: Int?
    @State private var buying = false
    @State private var qty = 1
    @State private var busy = false
    @State private var error = ""
    @State private var notice = ""
    @State private var freshCode = ""
    @State private var copied = false

    private var product: ShopProduct? {
        let list = kind == "ticket" ? app.tickets : app.vouchers
        return list.first { $0.id == productID }
    }

    private var owned: OwnedVoucher? {
        guard let ownedID else { return nil }
        return app.ownedVouchers.first { $0.id == ownedID }
    }

    private var code: String {
        if !freshCode.isEmpty { return freshCode }
        return owned?.code ?? ""
    }

    var body: some View {
        let item = product
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                hero(item)
                if !notice.isEmpty { Note(text: notice) }
                if !code.isEmpty { codeCard }
                if ownedID == nil, let item { priceRow(item) }
                VStack(alignment: .leading, spacing: 8) {
                    Text(item?.name ?? owned?.name ?? "")
                        .appFont(size: 20, weight: .semibold)
                        .foregroundStyle(Theme.navy)
                    if let detail = item?.detail, !detail.isEmpty {
                        Text(detail)
                            .appFont(size: 14)
                            .foregroundStyle(Theme.muted)
                    }
                }
                if let item { terms(item) }
                if kind == "ticket" {
                    Text(app.text(.giveawayRules))
                        .appFont(size: 13)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 16)
                }
                if let item { footer(item) }
                if ownedID == nil, let item { buyBar(item) }
                if !error.isEmpty { Note(text: error, bad: true) }
            }
            .padding(.bottom, 40)
        }
        .background(Theme.foam)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $buying) {
            if let item { buySheet(item) }
        }
    }

    private func hero(_ item: ShopProduct?) -> some View {
        ZStack(alignment: .top) {
            ShopPhoto(url: item?.photo ?? owned?.photo, height: 264)
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left")
                        .appFont(size: 16, weight: .bold)
                        .foregroundStyle(Theme.navy)
                        .frame(width: 32, height: 32)
                        .background(.white.opacity(0.7))
                        .clipShape(Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Words(lang: app.lang).back)
                Spacer()
                HStack(spacing: 6) {
                    CoinMark(size: 16)
                    Text(shopAmount(app.user?.spendable ?? 0))
                        .appFont(size: 14, weight: .semibold)
                        .foregroundStyle(ShopColor.gold)
                }
                .padding(.leading, 4)
                .padding(.trailing, 8)
                .padding(.vertical, 4)
                .background(Theme.navy)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
        }
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 16, bottomTrailingRadius: 16))
    }

    private var codeCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(app.text(.yourCode))
                .appFont(size: 13)
                .foregroundStyle(Theme.muted)
            HStack {
                Text(voucherCode(code))
                    .appFont(size: 18, weight: .bold)
                    .foregroundStyle(Theme.navy)
                Spacer()
                Button {
                    UIPasteboard.general.string = code.filter { !$0.isWhitespace && $0 != "-" }
                    copied = true
                } label: {
                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        .appFont(size: 16, weight: .semibold)
                        .foregroundStyle(Theme.navy)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.06), radius: 8, y: 2)
        .padding(.horizontal, 16)
    }

    private func priceRow(_ item: ShopProduct) -> some View {
        HStack {
            Text(item.kind == "ticket" ? "\(item.daysLeft ?? 0) \(app.text(.daysLeft))" : item.badge)
                .appFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.navy)
                .padding(.horizontal, 16)
                .frame(height: 36)
                .background(Theme.sageTint)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .opacity((item.kind == "ticket" ? item.daysLeft != nil : !item.badge.isEmpty) ? 1 : 0)
            Spacer()
            HStack(spacing: 8) {
                CoinMark(size: 24)
                Text(shopAmount(item.price))
                    .appFont(size: 18, weight: .semibold)
            }
            .foregroundStyle(Theme.navy)
            .padding(.leading, 8)
            .padding(.trailing, 16)
            .frame(height: 36)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.navy, lineWidth: 1))
        }
        .padding(.horizontal, 16)
    }

    @ViewBuilder
    private func terms(_ item: ShopProduct) -> some View {
        let lines = termLines(item.terms)
        if !lines.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(app.text(.termsTitle))
                    .appFont(size: 16, weight: .semibold)
                    .foregroundStyle(Theme.navy)
                ForEach(lines, id: \.self) { line in
                    HStack(alignment: .top, spacing: 8) {
                        Text("•").foregroundStyle(Theme.ink)
                        Text(line)
                            .appFont(size: 16)
                            .foregroundStyle(Theme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    @ViewBuilder
    private func footer(_ item: ShopProduct) -> some View {
        let lines = item.footer
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if !lines.isEmpty || mapURL(item.map) != nil {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                        Text(line)
                            .appFont(size: index == 0 ? 14 : 13, weight: index == 0 ? .semibold : .regular)
                            .foregroundStyle(Theme.navy)
                    }
                }
                Spacer()
                if let url = mapURL(item.map) {
                    Link(destination: url) {
                        HStack(spacing: 4) {
                            if !placeLabel(item.map).isEmpty {
                                Text(placeLabel(item.map))
                                    .appFont(size: 16, weight: .semibold)
                            }
                            Image(systemName: "mappin.circle.fill")
                        }
                        .foregroundStyle(Theme.navy)
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    @ViewBuilder
    private func buyBar(_ item: ShopProduct) -> some View {
        if item.left < 1 {
            Note(text: app.text(.limitReached), bad: true).padding(.horizontal, 16)
        } else {
            Button {
                qty = 1
                error = ""
                buying = true
            } label: {
                Text(item.kind == "ticket" ? app.text(.join) : app.text(.buy))
                    .appFont(size: 16, weight: .semibold)
                    .foregroundStyle(ShopColor.gold)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(Theme.navy)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
        }
    }

    private func buySheet(_ item: ShopProduct) -> some View {
        let cost = item.price * qty
        let balance = app.user?.spendable ?? 0
        let next = balance - cost
        return VStack(alignment: .leading, spacing: 16) {
            Text(item.name)
                .appFont(size: 20, weight: .semibold)
                .foregroundStyle(Theme.ink)
            if !item.detail.isEmpty {
                Text(item.detail)
                    .appFont(size: 13)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(3)
            }
            HStack {
                HStack(spacing: 8) {
                    CoinMark(size: 24)
                    Text(shopAmount(item.price))
                        .appFont(size: 18, weight: .semibold)
                        .foregroundStyle(Theme.navy)
                }
                Spacer()
                if item.kind == "ticket" || item.left > 1 {
                    HStack(spacing: 8) {
                        step("minus") { if qty > 1 { qty -= 1 } }
                        Text("\(qty)").appFont(size: 18, weight: .heavy).frame(minWidth: 24)
                        step("plus") { if qty < item.left { qty += 1 } }
                    }
                }
            }
            if item.limit > 0 {
                Text("\(app.text(.maxEach)): \(item.limit)")
                    .appFont(size: 13, weight: .semibold)
                    .foregroundStyle(Theme.muted)
            }
            Divider()
            balanceLine(app.text(.currentBalance), balance, emphasize: false)
            balanceLine(app.text(.newBalance), next, emphasize: true)
            if next < 0 { Note(text: app.text(.notEnough), bad: true) }
            if !error.isEmpty { Note(text: error, bad: true) }
            Button {
                Task { await buy(item) }
            } label: {
                ZStack {
                    if busy { ProgressView().tint(ShopColor.gold) }
                    else { Text(app.text(.take)).appFont(size: 16, weight: .semibold) }
                }
                .foregroundStyle(ShopColor.gold)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(Theme.navy)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            .disabled(busy || next < 0)
        }
        .padding(20)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func balanceLine(_ title: String, _ value: Int, emphasize: Bool) -> some View {
        HStack {
            Text(title).foregroundStyle(Theme.muted)
            Spacer()
            Text(shopAmount(value))
                .appFont(size: 16, weight: .bold)
                .foregroundStyle(emphasize && value < 0 ? Theme.danger : Theme.navy)
            Text(app.text(.coins))
                .appFont(size: 13)
                .foregroundStyle(Theme.muted)
        }
    }

    private func step(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .appFont(size: 14, weight: .bold)
                .foregroundStyle(Theme.navy)
                .frame(width: 44, height: 44)
                .background(Theme.sageTint)
                .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(icon == "minus" ? "−" : "+")
    }

    private func buy(_ item: ShopProduct) async {
        guard qty >= 1, qty <= item.left else {
            error = app.text(.limitReached)
            return
        }
        guard (app.user?.spendable ?? 0) >= item.price * qty else {
            error = app.text(.notEnough)
            return
        }
        busy = true
        defer { busy = false }
        do {
            if item.kind == "ticket" {
                try await app.buyTicket(item.id, qty: qty)
            } else {
                try await app.buyVoucher(item.id, qty: qty)
                freshCode = app.ownedVouchers.last { $0.voucherID == item.id }?.code ?? freshCode
            }
            notice = app.text(.bought)
            error = ""
            buying = false
        } catch {
            self.error = shopError(error)
        }
    }

    private func shopError(_ error: Error) -> String {
        let text = app.describe(error).lowercased()
        if text.contains("not enough") { return app.text(.notEnough) }
        if text.contains("limit") { return app.text(.limitReached) }
        return app.describe(error)
    }
}

private struct ShopOfferCard: View {
    @Environment(AppModel.self) private var app
    let item: ShopProduct
    var code: String?
    var ownedQty: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                ShopPhoto(url: item.photo, ratio: 4 / 3)
                if !badge.isEmpty {
                    Text(badge)
                        .appFont(size: 13, weight: .bold)
                        .foregroundStyle(Theme.navy)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Theme.sageTint)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .padding(8)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(item.name)
                    .appFont(size: 13, weight: .semibold)
                    .foregroundStyle(Theme.navy)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .topLeading)
                HStack(spacing: 6) {
                    Text(subtitle)
                        .appFont(size: 13)
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if let price {
                        HStack(spacing: 4) {
                            if ownedQty != nil {
                                Image(systemName: "ticket.fill")
                                    .appFont(size: 12, weight: .bold)
                                    .foregroundStyle(ShopColor.gold)
                            } else {
                                CoinMark(size: 16)
                            }
                            Text(shopAmount(price))
                                .appFont(size: 13, weight: .bold)
                                .foregroundStyle(Theme.navy)
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .padding(.bottom, 12)
        }
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.08), radius: 4, y: 2)
    }

    private var badge: String {
        if code != nil { return "" }
        if item.kind == "ticket", let days = item.daysLeft { return "\(days)" }
        return item.badge
    }

    private var subtitle: String {
        if let code, !code.isEmpty { return voucherCode(code) }
        if let ownedQty { return "\(ownedQty)" }
        if item.kind == "ticket", let days = item.daysLeft {
            return "\(days) \(app.text(.daysLeft))"
        }
        return item.category
    }

    private var price: Int? {
        if code != nil { return nil }
        if let ownedQty { return ownedQty }
        return item.price
    }
}

private struct ShopRail<Item: Identifiable, Card: View>: View where Item.ID: Hashable {
    let items: [Item]
    var perPage: Int
    @ViewBuilder var card: (Item) -> Card
    @State private var page: Int?
    @State private var width: CGFloat = 0

    private var pages: [[Item]] {
        guard perPage > 0, !items.isEmpty else { return [] }
        return stride(from: 0, to: items.count, by: perPage).map { start in
            Array(items[start..<min(start + perPage, items.count)])
        }
    }

    private var rows: Int { max(1, perPage / 2) }

    var body: some View {
        VStack(spacing: 10) {
            ZStack(alignment: .trailing) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 10) {
                        ForEach(Array(pages.enumerated()), id: \.offset) { index, group in
                            LazyVGrid(
                                columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                                spacing: 10
                            ) {
                                ForEach(group) { item in card(item) }
                            }
                            .frame(width: max(0, width - 36))
                            .id(index)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $page, anchor: .leading)
                if pages.count > 1, (page ?? 0) < pages.count - 1 {
                    Button {
                        withAnimation(.easeOut(duration: 0.25)) {
                            page = min((page ?? 0) + 1, pages.count - 1)
                        }
                    } label: {
                        Image(systemName: "chevron.right")
                            .appFont(size: 13, weight: .bold)
                            .foregroundStyle(Theme.navy)
                            .frame(width: 28, height: 28)
                            .background(Theme.sageTint)
                            .clipShape(Circle())
                            .shadow(color: Theme.navy.opacity(0.18), radius: 4, y: 2)
                    }
                    .buttonStyle(.plain)
                    .offset(x: 8)
                }
            }
            .frame(height: height)
            if pages.count > 1 {
                HStack(spacing: 6) {
                    ForEach(pages.indices, id: \.self) { index in
                        Capsule()
                            .fill(index == (page ?? 0) ? Theme.navy : ShopColor.dot)
                            .frame(width: index == (page ?? 0) ? 16 : 6, height: 6)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .background {
            GeometryReader { geo in
                Color.clear.preference(key: ShopWidthKey.self, value: geo.size.width)
            }
        }
        .onPreferenceChange(ShopWidthKey.self) { width = $0 }
        .onChange(of: items.count) { _, _ in page = 0 }
    }

    private var height: CGFloat {
        let pageWidth = max(width - 36, 120)
        let card = (pageWidth - 10) / 2
        let row = card * 3 / 4 + 78
        return CGFloat(rows) * row + CGFloat(max(0, rows - 1)) * 10
    }
}

private struct ShopWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private struct ShopMoreLabel: View {
    let title: String
    var icon: String?

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus")
                .appFont(size: 16, weight: .bold)
                .foregroundStyle(Theme.navy)
                .frame(width: 40, height: 40)
                .overlay(Circle().stroke(Theme.navy, lineWidth: 1.5))
            HStack(spacing: 4) {
                Text(title)
                    .appFont(size: 14)
                    .foregroundStyle(Theme.navy)
                if let icon {
                    Image(systemName: icon)
                        .appFont(size: 13, weight: .bold)
                        .foregroundStyle(Theme.navy)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 52)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.08), radius: 4, y: 2)
    }
}

private struct ShopOwnedListView: View {
    @Environment(AppModel.self) private var app
    let kind: String

    var body: some View {
        VStack(spacing: 0) {
            ShopTopBar(title: kind == "ticket" ? app.text(.myTickets) : app.text(.myVouchers))
            ScrollView {
                if kind == "ticket" {
                    if app.ownedTickets.isEmpty {
                        empty(app.text(.noTickets))
                    } else {
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(app.ownedTickets) { item in
                                NavigationLink(value: ShopLink.offer(item.id, "ticket")) {
                                    ShopOfferCard(item: ticket(item), ownedQty: item.qty)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(16)
                    }
                } else if app.ownedVouchers.isEmpty {
                    empty(app.text(.noVouchers))
                } else {
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(app.ownedVouchers) { item in
                            NavigationLink(value: ShopLink.owned(item.id)) {
                                ShopOfferCard(item: voucher(item), code: item.code)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                }
            }
        }
        .background(Theme.foam)
        .toolbar(.hidden, for: .navigationBar)
    }

    private var columns: [GridItem] {
        [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
    }

    private func empty(_ text: String) -> some View {
        Text(text)
            .appFont(size: 14)
            .foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity)
            .padding(.top, 32)
    }

    private func voucher(_ item: OwnedVoucher) -> ShopProduct {
        app.vouchers.first { $0.id == item.voucherID }
            ?? ShopProduct(id: item.voucherID, name: item.name, price: 0, kind: "voucher", limit: 0, owned: 1, detail: "", category: "", badge: "", photo: item.photo, ends: "", terms: "", footer: "", map: "")
    }

    private func ticket(_ item: OwnedTicket) -> ShopProduct {
        app.tickets.first { $0.id == item.id }
            ?? ShopProduct(id: item.id, name: item.name, price: 0, kind: "ticket", limit: 0, owned: item.qty, detail: "", category: "", badge: "", photo: item.photo, ends: "", terms: "", footer: "", map: "")
    }
}

private struct ShopTopBar: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appLanguage) private var lang
    let title: String

    var body: some View {
        ZStack {
            Text(title)
                .appFont(size: 18, weight: .semibold)
                .foregroundStyle(Theme.navy)
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left")
                        .appFont(size: 16, weight: .bold)
                        .foregroundStyle(Theme.navy)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Words(lang: lang).back)
                Spacer()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.white)
    }
}

private struct CoinMark: View {
    var size: CGFloat = 16

    var body: some View {
        ZStack {
            Circle().fill(
                LinearGradient(
                    colors: [
                        Color(red: 1, green: 0.85, blue: 0.33),
                        Color(red: 0.98, green: 0.61, blue: 0.09),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            Image(systemName: "star.fill")
                .appFont(size: size * 0.46, weight: .bold)
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}

private struct ShopPhoto: View {
    let url: URL?
    var height: CGFloat?
    var ratio: CGFloat?

    var body: some View {
        ZStack {
            Theme.sageTint
            if let url {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .aspectRatio(height == nil ? ratio : nil, contentMode: .fit)
        .clipped()
    }
}

private func shopAmount(_ value: Int) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.groupingSeparator = ","
    formatter.locale = Locale(identifier: "en_US_POSIX")
    return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
}

private func voucherCode(_ raw: String) -> String {
    let clean = raw.filter { !$0.isWhitespace && $0 != "-" }
    guard !clean.isEmpty else { return "" }
    var parts: [String] = []
    var rest = Substring(clean)
    while !rest.isEmpty {
        parts.append(String(rest.prefix(2)))
        rest = rest.dropFirst(2)
    }
    return parts.joined(separator: " - ")
}

private func termLines(_ raw: String) -> [String] {
    raw.components(separatedBy: .newlines)
        .map { line in
            var text = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if let first = text.first, "•-–".contains(first) {
                text = String(text.dropFirst()).trimmingCharacters(in: .whitespaces)
            }
            return text
        }
        .filter { !$0.isEmpty }
}

private func mapURL(_ raw: String) -> URL? {
    let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { return nil }
    if let url = URL(string: text), let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
        return url
    }
    let parts = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
    guard parts.count == 2, let lat = Double(parts[0]), let lng = Double(parts[1]) else { return nil }
    return URL(string: "https://maps.apple.com/?ll=\(lat),\(lng)")
}

private func placeLabel(_ raw: String) -> String {
    let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if text.isEmpty || text.contains("http") || text.contains("://") { return "" }
    let parts = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
    if parts.count == 2, Double(parts[0]) != nil, Double(parts[1]) != nil { return "" }
    return text
}
