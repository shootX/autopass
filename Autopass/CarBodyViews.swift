import SwiftUI

/// A car whose body type is not confirmed. The driver picks one of the types geoapi.ge named (the server checks
/// the pick), or asks geoapi.ge again when it could not tell. No package and no QR for this car until then;
/// the other cars keep working.
struct CarBodyCard: View {
    let car: Car
    @Environment(AppModel.self) private var app
    @State private var busy = false
    @State private var message = ""
    @State private var picking = false

    private var w: Words { Words(lang: app.lang) }
    private var choosing: Bool { car.bodyStatus == .choose && !car.bodyTypes.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s8) {
            Text(choosing ? w.bodyToChoose : w.bodyNotKnown)
                .textBodyStrong()
                .foregroundStyle(Theme.ink)
            Text(w.bodyBlocks)
                .textSecondary()
                .foregroundStyle(Theme.ink2)
            if choosing && car.bodyIncomplete {
                Text(w.bodyIncomplete)
                    .textSecondary()
                    .foregroundStyle(Theme.muted)
            }
            if busy {
                ProgressView().tint(Theme.navy)
            } else if choosing {
                GhostButton(title: w.bodyPick) { picking = true }
            } else {
                TextButton(title: w.bodyCheck) { Task { await check() } }
            }
            if !message.isEmpty { Note(text: message, bad: true) }
        }
        .padding(Theme.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.warningTint, in: RoundedRectangle(cornerRadius: Theme.Radius.list))
        .confirmationDialog(w.bodyType, isPresented: $picking, titleVisibility: .visible) {
            ForEach(car.bodyTypes, id: \.self) { key in
                Button(BodyLabel.title(key, app.lang)) { Task { await choose(key) } }
            }
            Button(app.text(.cancel), role: .cancel) {}
        }
    }

    private func choose(_ key: String) async {
        busy = true
        defer { busy = false }
        do {
            try await app.chooseBody(carID: car.id, type: key)
            message = ""
        } catch {
            message = app.describe(error)
        }
    }

    private func check() async {
        busy = true
        defer { busy = false }
        do {
            message = try await app.recheckBody(carID: car.id)
        } catch {
            message = app.describe(error)
        }
    }
}

extension Words {
    var bodyToChoose: String { pick("ძარის ტიპი დასაზუსტებელია", "Body type to be confirmed", "Тип кузова нужно уточнить") }
    var bodyNotKnown: String { pick("ძარის ტიპი ჯერ ვერ დადგინდა", "Body type not known yet", "Тип кузова пока не определён") }
    var bodyBlocks: String {
        pick("სანამ ძარის ტიპი არ დადასტურდება, ამ მანქანისთვის პაკეტი და QR კოდი მიუწვდომელია. სხვა მანქანები ჩვეულებრივ მუშაობს.",
             "Until the body type is confirmed, packages and the QR code are not available for this car. Your other cars work as usual.",
             "Пока тип кузова не подтверждён, пакет и QR-код для этой машины недоступны. Остальные машины работают как обычно.")
    }
    var bodyIncomplete: String {
        pick("კატალოგი ამ მოდელის ყველა ვარიანტს არ ასახელებს. თუ შენი ძარა სიაში არ არის, მიმართე მხარდაჭერას.",
             "The catalog does not name every variant of this model. If your body type is not listed, contact support.",
             "Каталог называет не все варианты этой модели. Если вашего кузова нет в списке, обратитесь в поддержку.")
    }
    var bodyPick: String { pick("ძარის ტიპის არჩევა", "Choose the body type", "Выбрать тип кузова") }
    var bodyCheck: String { pick("ხელახლა შემოწმება", "Check again", "Проверить снова") }
    /// Add car: the year has several types and the pick may wait.
    var bodyLater: String {
        pick("შეგიძლია ახლა აირჩიო ან მოგვიანებით. არჩევამდე პაკეტი და QR კოდი მიუწვდომელია.",
             "You can choose now or later. Until then packages and the QR code are not available.",
             "Можно выбрать сейчас или позже. До выбора пакет и QR-код недоступны.")
    }
    /// Add car: geoapi.ge names no type for the model in that year, or did not answer.
    var bodyUnknownOnAdd: String {
        pick("კატალოგი ამ მოდელის ძარის ტიპს ვერ ასახელებს. მანქანა შეინახება, ძარის ტიპი მოგვიანებით დაზუსტდება.",
             "The catalog does not name a body type for this model. The car will be saved and its body type confirmed later.",
             "Каталог не называет тип кузова этой модели. Машина сохранится, тип кузова уточнится позже.")
    }
    var bodyCompanyNote: String {
        pick("ძარის ტიპი დასაზუსტებელია: აირჩიე „მანქანებში“. მანამდე QR კოდი არ მუშაობს.",
             "The body type needs confirming: choose it in Cars. Until then the QR code doesn't work.",
             "Тип кузова нужно уточнить: выберите его в разделе «Машины». До этого QR-код не работает.")
    }
}
