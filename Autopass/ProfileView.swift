import SwiftUI

struct ProfileView: View {
    @Environment(AppModel.self) private var app
    @State private var name = ""
    @State private var surname = ""
    @State private var sex = ""
    @State private var error = ""
    @State private var notice = ""
    @State private var busy = false
    @State private var confirmLogout = false
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Screen {
                HStack(spacing: 14) {
                    Text(personInitials(app.user?.name ?? "", app.user?.surname ?? "", app.user?.phone ?? ""))
                        .font(.system(size: 19, weight: .heavy))
                        .foregroundStyle(Theme.navy)
                        .frame(width: 58, height: 58)
                        .background(Theme.sageTint)
                        .clipShape(Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(app.user?.displayName ?? "")
                            .font(.system(size: 20, weight: .heavy))
                            .foregroundStyle(Theme.ink)
                        if let phone = app.user?.phone, !phone.isEmpty {
                            Text(phone)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.muted)
                        }
                    }
                }
                NavigationLink { PointsView() } label: {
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
                    .overlay(alignment: .topTrailing) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 40, height: 40)
                            .background(Theme.sageTint)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .padding(16)
                    }
                }
                .buttonStyle(.plain)
                if !notice.isEmpty { Note(text: notice) }
                if !error.isEmpty { Note(text: error, bad: true) }
                if app.user?.isManager != true {
                    VStack(spacing: 8) {
                        NavigationLink { PointsView() } label: { menuRow(app.text(.myPoints), "star.fill", value: "\(app.user?.spendable ?? 0)") }
                        NavigationLink { CarsView() } label: { menuRow(app.text(.cars), "car.fill", value: "\(app.cars.count)") }
                        Button { app.tab = 3 } label: { menuRow(app.text(.shop), "bag.fill", value: "") }
                            .buttonStyle(.plain)
                        NavigationLink { PackagesView() } label: { menuRow(app.text(.packages), "ticket.fill", value: "\(app.passes.count)") }
                    }
                }
                Text(app.text(.language)).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.muted)
                HStack(spacing: 8) {
                    lang("ka", "ქართული")
                    lang("en", "English")
                    lang("ru", "Русский")
                }
                Entry(title: app.text(.name), text: $name)
                Entry(title: app.text(.surname), text: $surname)
                Text(app.text(.sex)).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.muted)
                HStack(spacing: 8) {
                    sexButton(.male, "male")
                    sexButton(.female, "female")
                }
                PrimaryButton(title: app.text(.save), loading: busy, action: save)
                if let url = URL(string: "https://wash.socialsave.cc/privacy") {
                    Link(app.text(.privacy), destination: url)
                        .font(.system(size: 16, weight: .bold))
                }
                Button(app.text(.logout)) { confirmLogout = true }
                    .buttonStyle(.plain)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.navy)
                Button(app.text(.deleteAccount)) { confirmDelete = true }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.danger)
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear(perform: fill)
            .confirmationDialog(app.text(.signOutTitle), isPresented: $confirmLogout, titleVisibility: .visible) {
                Button(app.text(.logout), role: .destructive) { Task { await app.logout() } }
                Button(app.text(.cancel), role: .cancel) {}
            }
            .confirmationDialog(app.text(.deleteConfirm), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(app.text(.deleteAccount), role: .destructive) { Task { await erase() } }
                Button(app.text(.cancel), role: .cancel) {}
            }
        }
    }

    private func menuRow(_ title: String, _ icon: String, value: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 42, height: 42)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            Text(title)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.ink)
            Spacer()
            if !value.isEmpty {
                Text(value)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            Image(systemName: "chevron.right")
                .foregroundStyle(Theme.muted)
        }
        .padding(.leading, 8)
        .padding(.trailing, 14)
        .frame(height: 58)
        .background(Theme.field)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func sexButton(_ key: CopyKey, _ value: String) -> some View {
        Button(app.text(key)) { sex = value }
            .buttonStyle(.plain)
            .font(.system(size: 14, weight: .bold))
            .padding(.horizontal, 14)
            .frame(height: 40)
            .foregroundStyle(Theme.ink)
            .background(sex == value ? Theme.sageTint : Theme.field)
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func lang(_ code: String, _ title: String) -> some View {
        Button(title) { app.setLang(code) }
            .buttonStyle(.plain)
            .font(.system(size: 14, weight: .bold))
            .padding(.horizontal, 12)
            .frame(height: 40)
            .foregroundStyle(Theme.ink)
            .background(app.lang == code ? Theme.sageTint : Theme.field)
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func fill() {
        name = app.user?.name ?? ""
        surname = app.user?.surname ?? ""
        sex = app.user?.sex ?? ""
    }

    private func save() {
        busy = true
        Task {
            defer { busy = false }
            do {
                try await app.saveProfile(name: name.trimmingCharacters(in: .whitespaces), surname: surname.trimmingCharacters(in: .whitespaces), sex: sex)
                notice = app.text(.save)
                error = ""
            } catch {
                self.error = app.describe(error)
            }
        }
    }

    private func erase() async {
        do { try await app.deleteAccount() } catch { self.error = app.describe(error) }
    }
}
