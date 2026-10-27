# Autopass — ტესტირების ინსტრუქცია

## რას ფარავს

| ფენა | ფაილები | დაფარვა |
|---|---|---|
| ლოგიკა | `APIClient`, `AppModel`, `DataStore`, `JSONValue`, `KeychainStore`, `Models`, `Copy` | 100% (`APIClient` — 2 მიუწვდომელი ხაზის გარდა) |
| UI | SwiftUI View-ები, `ScannerController`, `CheckoutController` | unit ტესტით არ იფარება, საჭიროა XCUITest + სატესტო backend |

`APIClient.swift`-ის ორი ხაზი iOS 17+-ზე ფიზიკურად ვერ შესრულდება:
- `guard let url = URL(string:) else { throw ... }` — `URL(string:)` ყველა სიმბოლოს თვითონ ახდენს percent-encode-ს და `nil`-ს არ აბრუნებს.
- `JSONSerialization.data` `catch` — არასწორ ობიექტზე ObjC exception იყრება, Swift error არა.

ქსელი არ გამოიყენება: `URLSessionConfiguration.default` იცვლება mock-ით (`MockURLProtocol`), ყველა პასუხი ტესტშივე იწერება.

---

## 1. Test target-ის დამატება

1. Xcode → **File → New → Target → iOS → Unit Testing Bundle**.
2. Product Name: `AutopassTests`, Testing System: **XCTest**, Target to be Tested: **Autopass**.
3. `AutopassTests` target → Build Settings → **Swift Language Version = Swift 5**.
4. Scheme `Autopass` → Edit Scheme → Test → დარწმუნდი რომ `AutopassTests` ჩამატებულია, Options → **Code Coverage: on** (target: `Autopass`).
5. Xcode-ის შექმნილი `AutopassTests/AutopassTests.swift` წაშალე და ჩასვი ქვემოთ მოცემული ფაილები `AutopassTests/` საქაღალდეში.

---

## 2. ფაილები

### `AutopassTests/Support.swift`

```swift
import Foundation
import XCTest
@testable import Autopass

struct Reply {
    var status = 200
    var body = Data()
    var headers: [String: String] = [:]
    var delay: TimeInterval = 0
    var failure = false
    var plain = false

    static func json(_ object: Any, status: Int = 200, headers: [String: String] = [:], delay: TimeInterval = 0) -> Reply {
        Reply(status: status, body: try! JSONSerialization.data(withJSONObject: object), headers: headers, delay: delay)
    }

    static func text(_ value: String, status: Int = 200) -> Reply {
        Reply(status: status, body: Data(value.utf8))
    }

    static let ok = json(["success": true])
    static let offline = Reply(failure: true)
    static let notHTTP = Reply(plain: true)
}

enum Net {
    private static let lock = NSLock()
    private static var replies: [String: [Reply]] = [:]
    private static var log: [URLRequest] = []
    private static let base = "https://wash.socialsave.cc/api/"

    private static let installed: Void = {
        let original = class_getClassMethod(URLSessionConfiguration.self, NSSelectorFromString("defaultSessionConfiguration"))!
        let mocked = class_getClassMethod(URLSessionConfiguration.self, #selector(URLSessionConfiguration.mockedDefault))!
        method_exchangeImplementations(original, mocked)
    }()

    static func reset() async {
        _ = installed
        on("refresh/logout", .ok)
        KeychainStore.save("probe")
        await APIClient.shared.endSession()
        precondition(!calls("refresh/logout").isEmpty, "APIClient.shared was created before the mock. Reset the simulator keychain.")
        lock.withLock {
            replies = [:]
            log = []
        }
        KeychainStore.clear()
        HTTPCookieStorage.shared.cookies?.forEach(HTTPCookieStorage.shared.deleteCookie)
    }

    static func on(_ path: String, _ list: Reply...) {
        lock.withLock { replies[path] = list }
    }

    static func calls(_ path: String) -> [URLRequest] {
        lock.withLock { log.filter { key($0) == path } }
    }

    static func body(_ request: URLRequest?) -> [String: Any] {
        guard let data = request?.httpBody else { return [:] }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    }

    fileprivate static func take(_ request: URLRequest) -> Reply {
        lock.withLock {
            log.append(request)
            let path = key(request)
            guard var list = replies[path], !list.isEmpty else {
                return .json(["error": "no stub: \(path)"], status: 404)
            }
            let reply = list.count > 1 ? list.removeFirst() : list[0]
            replies[path] = list
            return reply
        }
    }

    private static func key(_ request: URLRequest) -> String {
        String(request.url?.absoluteString.dropFirst(base.count) ?? "")
    }
}

final class MockURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var captured = request
        if captured.httpBody == nil, let stream = captured.httpBodyStream {
            captured.httpBody = Data(reading: stream)
        }
        let reply = Net.take(captured)
        let finish = { [weak self] in
            guard let self, let client = self.client, let url = self.request.url else { return }
            if reply.failure {
                client.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
                return
            }
            let response: URLResponse = reply.plain
                ? URLResponse(url: url, mimeType: nil, expectedContentLength: 0, textEncodingName: nil)
                : HTTPURLResponse(url: url, statusCode: reply.status, httpVersion: "HTTP/1.1", headerFields: reply.headers)!
            client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client.urlProtocol(self, didLoad: reply.body)
            client.urlProtocolDidFinishLoading(self)
        }
        if reply.delay > 0 {
            DispatchQueue.global().asyncAfter(deadline: .now() + reply.delay, execute: finish)
        } else {
            finish()
        }
    }

    override func stopLoading() {}
}

extension URLSessionConfiguration {
    @objc class func mockedDefault() -> URLSessionConfiguration {
        let config = mockedDefault()
        config.protocolClasses = [MockURLProtocol.self]
        return config
    }
}

private extension Data {
    init(reading stream: InputStream) {
        self.init()
        stream.open()
        defer { stream.close() }
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            append(buffer, count: count)
        }
    }
}

enum Fixture {
    static let user: [String: Any] = [
        "id": 7, "name": "Nika", "surname": "B", "phone": "995555000111", "email": "n@x.ge",
        "sex": "male", "role": 1, "points": 50, "test_points": 20, "referrals_count": 3,
    ]

    static func product(id: Int = 1, limit: Int = 0, owned: Int = 0, ends: String = "") -> ShopProduct {
        ShopProduct(id: id, name: "", price: 0, kind: "voucher", limit: limit, owned: owned, detail: "",
                    category: "", badge: "", photo: nil, ends: ends, terms: "", footer: "", map: "")
    }

    static func day(_ offset: Int) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Calendar.current.date(byAdding: .day, value: offset, to: Date())!)
    }
}

func serverError(_ text: String) -> String {
    String(describing: APIError.server(text))
}

func assertThrows(_ expected: String, file: StaticString = #filePath, line: UInt = #line, _ body: () async throws -> Void) async {
    do {
        try await body()
        XCTFail("expected \(expected)", file: file, line: line)
    } catch {
        XCTAssertEqual(String(describing: error), expected, file: file, line: line)
    }
}

@MainActor
func waitUntil(timeout: TimeInterval = 2, _ condition: () -> Bool) async throws {
    let deadline = Date().addingTimeInterval(timeout)
    while !condition() {
        guard Date() < deadline else { return XCTFail("timeout") }
        try await Task.sleep(nanoseconds: 20_000_000)
    }
}
```

### `AutopassTests/JSONTests.swift`

```swift
import XCTest
@testable import Autopass

final class JSONTests: XCTestCase {
    func testParse() throws {
        XCTAssertTrue(try JSON.parse(Data()).dictionary.isEmpty)
        XCTAssertEqual(try JSON.parse(Data(#"{"a":1}"#.utf8)).int("a"), 1)
        XCTAssertThrowsError(try JSON.parse(Data("{".utf8)))
    }

    func testContainers() {
        let json = JSON(["list": [1, 2], "null": NSNull()])
        XCTAssertEqual(json["list"]?.list.count, 2)
        XCTAssertEqual(json["list"]?.array.compactMap(\.int), [1, 2])
        XCTAssertNil(json["null"])
        XCTAssertNil(json["missing"])
        XCTAssertTrue(JSON(1).dictionary.isEmpty)
        XCTAssertTrue(JSON(1).list.isEmpty)
    }

    func testScalars() {
        let json = JSON(["s": "5", "n": 5, "f": 3.5, "b": true, "x": "abc"])
        XCTAssertEqual(json.string("s"), "5")
        XCTAssertEqual(json.string("n"), "5")
        XCTAssertNil(json.string("b"))

        XCTAssertEqual(json.int("n"), 5)
        XCTAssertEqual(json.int("f"), 3)
        XCTAssertEqual(json.int("s"), 5)
        XCTAssertNil(json.int("x"))
        XCTAssertNil(json.int("b"))

        XCTAssertEqual(json.double("f"), 3.5)
        XCTAssertEqual(json.double("n"), 5)
        XCTAssertEqual(json.double("s"), 5)
        XCTAssertNil(json.double("b"))

        XCTAssertEqual(json.bool("b"), true)
        XCTAssertNil(json.bool("n"))
        XCTAssertNil(json.bool("s"))
    }

    func testFailureText() {
        XCTAssertEqual(JSON(["error": "E"]).failureText, "E")
        XCTAssertEqual(JSON(["error": ["field": ["X"]]]).failureText, "X")
        XCTAssertEqual(JSON(["errors": ["a": [1, "Y"]]]).failureText, "Y")
        XCTAssertEqual(JSON(["message": ["k": "M"]]).failureText, "M")
        XCTAssertEqual(JSON(["message": "Plain"]).failureText, "Plain")
        XCTAssertNil(JSON(["error": "", "message": ""]).failureText)
        XCTAssertNil(JSON(["errors": ["a": 5, "b": [""]]]).failureText)
    }
}
```

### `AutopassTests/ModelsTests.swift`

```swift
import XCTest
@testable import Autopass

final class ModelsTests: XCTestCase {
    func testPhoneInput() {
        XCTAssertEqual(PhoneInput.api("+995 555 12 34 56"), "995555123456")
        XCTAssertEqual(PhoneInput.api("555 12 34 56"), "995555123456")
        XCTAssertNil(PhoneInput.api("455123456"))
        XCTAssertNil(PhoneInput.api("995555"))
        XCTAssertNil(PhoneInput.api("12345"))
    }

    func testPlateInput() {
        XCTAssertEqual(PlateInput.normalize("ab-123 cd9xyz"), "AB123CD")
        XCTAssertTrue(PlateInput.valid("AB123CD"))
        XCTAssertFalse(PlateInput.valid("A1"))
    }

    func testDateLabels() {
        XCTAssertEqual(dayLabel("2026-10-17T08:00:00Z"), "17.10.2026")
        XCTAssertEqual(dayLabel("2026/10"), "2026/10")
        XCTAssertEqual(clockLabel("9:5"), "09:05")
        XCTAssertEqual(clockLabel("12"), "")
        XCTAssertEqual(clockLabel("aa:00"), "")
    }

    func testAccount() throws {
        XCTAssertNil(Account(nil))
        XCTAssertNil(Account(JSON(["name": "x"])))

        let full = try XCTUnwrap(Account(JSON(Fixture.user)))
        XCTAssertEqual(full.id, 7)
        XCTAssertEqual(full.email, "n@x.ge")
        XCTAssertEqual(full.sex, "male")
        XCTAssertTrue(full.isManager)
        XCTAssertTrue(full.hasTestPoints)
        XCTAssertEqual(full.spendable, 30)
        XCTAssertEqual(full.referralsCount, 3)
        XCTAssertEqual(full.displayName, "Nika B")

        let bare = try XCTUnwrap(Account(JSON(["id": 1, "phone": "995"])))
        XCTAssertFalse(bare.isManager)
        XCTAssertFalse(bare.hasTestPoints)
        XCTAssertEqual(bare.spendable, 0)
        XCTAssertEqual(bare.displayName, "995")

        XCTAssertEqual(Account(JSON(["id": 2, "points": 5, "test_points": 9]))?.spendable, 0)
    }

    func testPointTx() {
        XCTAssertNil(PointTx(JSON([:])))
        let spent = PointTx(JSON(["id": 1, "amount": 10.4, "type": "outcome", "comment": "c", "created_at": "d"]))
        XCTAssertEqual(spent?.points, -10)
        XCTAssertEqual(spent?.comment, "c")
        XCTAssertEqual(spent?.created, "d")
        XCTAssertEqual(PointTx(JSON(["id": 2, "amount": "12.6"]))?.points, 13)
        XCTAssertEqual(PointTx(JSON(["id": 3, "type": "EXPENSE"]))?.points, 0)
        XCTAssertEqual(PointTx(JSON(["id": 4, "amount": 5, "type": "debit"]))?.points, -5)
    }

    func testReferralPerson() {
        XCTAssertNil(ReferralPerson(JSON([:])))
        XCTAssertEqual(ReferralPerson(JSON(["id": 1]))?.name, "—")
        XCTAssertEqual(ReferralPerson(JSON(["id": 1, "name": "Ana"]))?.name, "Ana")
    }

    func testBranch() throws {
        XCTAssertNil(Branch(JSON([:])))

        let open = try XCTUnwrap(Branch(JSON([
            "id": 1, "name": "N", "address": "A", "phone": "P",
            "work_start": "09:00:00", "work_end": "21:30:00", "location": "41.71, 44.78",
            "services": [["id": 3, "name": "Wash"], ["name": "skip"]],
        ])))
        XCTAssertEqual(open.hours, "09:00–21:30")
        XCTAssertEqual(open.coordinate.latitude, 41.71, accuracy: 0.0001)
        XCTAssertEqual(open.coordinate.longitude, 44.78, accuracy: 0.0001)
        XCTAssertTrue(open.hasPoint)
        XCTAssertEqual(open.services, [BranchService(id: 3, name: "Wash")])

        let allDay = try XCTUnwrap(Branch(JSON(["id": 2, "work_start": "00:00:00", "work_end": "00:00:00"])))
        XCTAssertEqual(allDay.hours, "24/7")
        XCTAssertFalse(allDay.hasPoint)
        XCTAssertTrue(allDay.services.isEmpty)

        let partial = try XCTUnwrap(Branch(JSON(["id": 3, "location": "41.7"])))
        XCTAssertEqual(partial.hours, "")
        XCTAssertEqual(partial.coordinate.longitude, 0)
        XCTAssertTrue(partial.hasPoint)
    }

    func testCar() {
        XCTAssertNil(Car(JSON([:])))
        let full = Car(JSON(["id": 1, "plate": "AA123BB", "year": 2020, "brand": ["name": "Toyota"], "model": ["name": "Prius"]]))
        XCTAssertEqual(full?.title, "AA123BB · Toyota Prius")
        XCTAssertEqual(full?.year, 2020)
        XCTAssertEqual(Car(JSON(["id": 2, "plate": "BB", "model": ["name": "X", "brand": ["name": "Y"]]]))?.brand, "Y")
        let bare = Car(JSON(["id": 3, "plate": "CC"]))
        XCTAssertEqual(bare?.title, "CC")
        XCTAssertNil(bare?.year)
        // Body type: never the model's guess while it waits; an older server without the status blocks nothing.
        let waiting = Car(JSON(["id": 4, "plate": "DD", "car_type": NSNull(), "body_status": "choose", "body_incomplete": true,
                                "body_types": [["key": "sedan", "name": "Sedan"], ["key": "wagon", "name": "Wagon"]],
                                "model": ["name": "Avensis", "type": "sedan"],
                                "company_car": ["mode": "washes", "washes_left": 2, "body_confirmed": false]]))
        XCTAssertEqual(waiting?.bodyStatus, .choose)
        XCTAssertEqual(waiting?.bodyTypes, ["sedan", "wagon"])
        XCTAssertEqual(waiting?.bodyIncomplete, true)
        XCTAssertEqual(waiting?.carType, "")
        XCTAssertEqual(waiting?.companyCar?.blocksQR, true)
        let old = Car(JSON(["id": 5, "plate": "EE", "model": ["name": "X", "type": "suv"]]))
        XCTAssertEqual(old?.bodyStatus, .confirmed)
        XCTAssertEqual(old?.carType, "suv")
    }

    func testVisit() throws {
        XCTAssertNil(Visit(JSON([:])))
        let full = try XCTUnwrap(Visit(JSON([
            "id": 1, "car_wash_id": 4, "date": "2026-10-17T00:00:00Z", "time": "9:30:00", "approved": 1,
            "car": ["plate": "AA"], "services": [["name": "A"], ["name": "B"]],
            "user": ["name": "N", "surname": "S"],
        ])))
        XCTAssertEqual(full.branchID, 4)
        XCTAssertEqual(full.date, "2026-10-17")
        XCTAssertEqual(full.time, "09:30")
        XCTAssertEqual(full.status, 1)
        XCTAssertEqual(full.plate, "AA")
        XCTAssertEqual(full.service, "A, B")
        XCTAssertEqual(full.person, "N S")

        let bare = try XCTUnwrap(Visit(JSON(["id": 2])))
        XCTAssertEqual(bare.branchID, 0)
        XCTAssertEqual(bare.date, "")
        XCTAssertEqual(bare.time, "")
        XCTAssertEqual(bare.service, "")
        XCTAssertEqual(bare.person, "")
    }

    func testWashPass() throws {
        XCTAssertNil(WashPass(JSON([:])))
        let pass = try XCTUnwrap(WashPass(JSON([
            "id": 1, "car": ["plate": "AA"], "number_of_washes": 4, "used_washes": 6,
            "start_date": "2026-01-01T00:00:00Z", "end_date": "2026-02-01T00:00:00Z", "renewal": true,
        ])))
        XCTAssertEqual(pass.left, 0)
        XCTAssertEqual(pass.start, "2026-01-01")
        XCTAssertEqual(pass.end, "2026-02-01")
        XCTAssertTrue(pass.renewal)
        XCTAssertEqual(WashPass(JSON(["id": 2, "number_of_washes": 4, "used_washes": 1]))?.left, 3)
    }

    func testCatalogOffer() {
        XCTAssertNil(CatalogOffer(JSON([:])))
        let offer = CatalogOffer(JSON(["id": 1, "washes": 8, "car_type": "sedan", "prices": [["id": 1, "month": 1, "price": 50.5], ["id": 2]]]))
        XCTAssertEqual(offer?.prices, [PriceOption(id: 1, month: 1, price: 50.5)])
        XCTAssertEqual(offer?.carType, "sedan")
        XCTAssertEqual(CatalogOffer(JSON(["id": 2, "prices": [["id": 1, "month": 3]]]))?.prices.first?.price, 0)
        XCTAssertEqual(CatalogOffer(JSON(["id": 3]))?.prices, [])
    }

    func testShopProduct() {
        XCTAssertEqual(Fixture.product(limit: 0).left, 99)
        XCTAssertEqual(Fixture.product(limit: 5, owned: 2).left, 3)
        XCTAssertEqual(Fixture.product(limit: 5, owned: 9).left, 0)
        XCTAssertNil(Fixture.product().daysLeft)
        XCTAssertEqual(Fixture.product(ends: Fixture.day(1)).daysLeft, 1)
    }

    func testShopPhoto() {
        XCTAssertNil(shopPhoto(nil))
        XCTAssertNil(shopPhoto("  "))
        XCTAssertNil(shopPhoto("NULL"))
        XCTAssertEqual(shopPhoto("//cdn.ge/a.png")?.absoluteString, "https://cdn.ge/a.png")
        XCTAssertEqual(shopPhoto("/img/a.png")?.absoluteString, "https://wash.socialsave.cc/img/a.png")
        XCTAssertEqual(shopPhoto("img/a.png")?.absoluteString, "https://wash.socialsave.cc/img/a.png")
        XCTAssertEqual(shopPhoto("https://x.ge/a.png")?.absoluteString, "https://x.ge/a.png")
    }

    func testScanHit() throws {
        let hit = try XCTUnwrap(ScanHit(JSON([
            "approve_token": "t",
            "package": ["id": 9, "car": ["plate": "AA"], "user": ["name": "N", "surname": "S"], "used_washes": 1, "number_of_washes": 4],
        ])))
        XCTAssertEqual(hit.packageID, 9)
        XCTAssertEqual(hit.token, "t")
        XCTAssertEqual(hit.plate, "AA")
        XCTAssertEqual(hit.person, "N S")
        XCTAssertEqual(hit.used, 1)
        XCTAssertEqual(hit.total, 4)

        let bare = try XCTUnwrap(ScanHit(JSON(["approve_token": "t", "package": ["id": 1]])))
        XCTAssertEqual(bare.plate, "")
        XCTAssertEqual(bare.person, "")
        XCTAssertEqual(bare.total, 0)

        XCTAssertNil(ScanHit(JSON(["package": ["id": 1]])))
        XCTAssertNil(ScanHit(JSON(["approve_token": "t"])))
        XCTAssertNil(ScanHit(JSON(["approve_token": "t", "package": [String: Any]()])))
    }

    func testHelpers() {
        XCTAssertEqual(personInitials("nika", "b", ""), "NB")
        XCTAssertEqual(personInitials("", "", "995 555 12"), "12")
        XCTAssertEqual(personInitials("", "", ""), "•")

        XCTAssertNil(daysUntil("bad"))
        XCTAssertEqual(daysUntil(Fixture.day(-5)), 0)
        XCTAssertEqual(daysUntil(Fixture.day(3) + "T10:00:00Z"), 3)

        XCTAssertEqual(washMarks(total: 0, left: 0), [])
        let ten = washMarks(total: 20, left: 10)
        XCTAssertEqual(ten.count, 10)
        XCTAssertEqual(ten.filter { $0 }.count, 5)
        XCTAssertEqual(washMarks(total: 4, left: -1), [false, false, false, false])
    }
}
```

### `AutopassTests/CopyTests.swift`

```swift
import XCTest
@testable import Autopass

final class CopyTests: XCTestCase {
    private let keys: [CopyKey] = [
        .login, .register, .password, .phone, .smsCode, .next, .save, .cancel, .forgot,
        .home, .branches, .branch, .book, .packages, .profile, .logout, .deleteAccount,
        .cars, .addCar, .plate, .brand, .model, .year, .points, .shop, .buy, .showQR,
        .scan, .approve, .name, .surname, .settings, .language, .privacy, .retry,
        .empty, .network, .sessionExpired, .conflict, .resetRequired, .smsHint, .testSms,
        .passwordChanged, .deleteConfirm, .noCars, .remaining, .renewal, .openMaps, .call,
        .agenda, .pending, .confirmed, .cancelled, .done, .expired, .moved,
        .month, .search, .service, .date, .time, .car, .booked, .remove,
        .cameraNeeded, .cameraDenied, .myVouchers, .ticket, .voucher, .male, .female, .sex,
        .signOutTitle, .offline, .errorGeneric, .washes, .price, .invalidPhone, .invalidPlate,
        .shortPassword, .badLogin, .choose, .bookAction, .rescan, .loading, .code,
        .welcome, .welcomeSub, .noAccount, .pickPackage, .list, .days, .washesLeft, .packageEnds, .activePackage, .add,
        .chooseMap,
        .myPoints, .history, .referrals, .people, .share, .buyPoints, .amount, .toPay,
        .noHistory, .yourLink, .copyLink, .copied, .how,
        .pointBuy, .pointRefer, .pointSwap, .refShare, .refEarn,
        .discounts, .giveaway, .myTickets, .qty, .total, .notEnough, .limitReached, .maxEach, .all,
        .balance, .coins, .daysLeft, .buyMore, .joinGiveaway, .noVouchers, .noTickets,
        .yourCode, .termsTitle, .take, .currentBalance, .newBalance, .bought, .join,
    ]

    func testEveryKeyInEveryLanguage() {
        for key in keys {
            let ka = Copy.text("ka", key)
            XCTAssertFalse(ka.isEmpty, "\(key)")
            XCTAssertFalse(Copy.text("en", key).isEmpty, "\(key)")
            XCTAssertFalse(Copy.text("ru", key).isEmpty, "\(key)")
            XCTAssertEqual(Copy.text("xx", key), ka, "\(key)")
        }
    }

    func testGreeting() {
        for lang in ["ka", "en", "ru"] {
            let values = Set([9, 15, 20].map { Copy.greeting(lang, $0) })
            XCTAssertEqual(values.count, 3, lang)
        }
        XCTAssertEqual(Copy.greeting("en", 9), "Good morning")
        XCTAssertEqual(Copy.greeting("ru", 20), "Добрый вечер")
        XCTAssertEqual(Copy.greeting("xx", 15), Copy.greeting("ka", 15))
    }
}
```

### `AutopassTests/KeychainTests.swift`

```swift
import XCTest
@testable import Autopass

final class KeychainTests: XCTestCase {
    override func tearDown() {
        KeychainStore.clear()
        super.tearDown()
    }

    func testRoundTrip() {
        KeychainStore.save("a")
        XCTAssertEqual(KeychainStore.read(), "a")
        KeychainStore.save("b")
        XCTAssertEqual(KeychainStore.read(), "b")
        KeychainStore.save("")
        XCTAssertNil(KeychainStore.read())
        KeychainStore.save("c")
        KeychainStore.clear()
        XCTAssertNil(KeychainStore.read())
    }
}
```

### `AutopassTests/APIClientTests.swift`

```swift
import XCTest
@testable import Autopass

final class APIClientTests: XCTestCase {
    private let api = APIClient.shared

    override func setUp() async throws {
        await Net.reset()
    }

    func testSendAdoptsTokenAndSendsBody() async throws {
        Net.on("login", .json(["success": true, "access_token": "T1"]))
        Net.on("me", .json(["user": ["id": 1]]))

        _ = try await api.send("/login/", method: "POST", body: ["a": 1], authorized: false)
        let login = try XCTUnwrap(Net.calls("login").first)
        XCTAssertEqual(login.httpMethod, "POST")
        XCTAssertEqual(login.value(forHTTPHeaderField: "Accept"), "application/json")
        XCTAssertEqual(login.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertNil(login.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(Net.body(login)["a"] as? Int, 1)

        let me = try await api.send("me")
        XCTAssertEqual(me["user"]?.int("id"), 1)
        XCTAssertEqual(Net.calls("me").first?.value(forHTTPHeaderField: "Authorization"), "Bearer T1")
    }

    func testAdopt() async throws {
        Net.on("me", .ok)
        await api.adopt("A")
        _ = try await api.send("me")
        XCTAssertEqual(Net.calls("me").last?.value(forHTTPHeaderField: "Authorization"), "Bearer A")

        await api.adopt("")
        _ = try await api.send("me")
        XCTAssertNil(Net.calls("me").last?.value(forHTTPHeaderField: "Authorization"))
    }

    func testEmptyTokenIsIgnoredAndBadJSONIsEmpty() async throws {
        Net.on("a", .json(["access_token": ""]))
        Net.on("b", .text("not json"))
        _ = try await api.send("a")
        let json = try await api.send("b")
        XCTAssertTrue(json.dictionary.isEmpty)
        XCTAssertNil(Net.calls("b").first?.value(forHTTPHeaderField: "Authorization"))
    }

    func testSendErrors() async {
        Net.on("reset", .json(["password_reset_required": true], status: 403))
        await assertThrows("resetRequired") { _ = try await self.api.send("reset") }

        Net.on("login", .json(["error": "Wrong"], status: 401))
        await assertThrows(serverError("Wrong")) { _ = try await self.api.send("login", authorized: false) }

        Net.on("login2", .text("", status: 401))
        await assertThrows(serverError("")) { _ = try await self.api.send("login2", authorized: false) }

        Net.on("me", .json([:], status: 401))
        await assertThrows("unauthorized") { _ = try await self.api.send("me", didRefresh: true) }

        Net.on("busy", .json([:], status: 409))
        await assertThrows("conflict") { _ = try await self.api.send("busy") }

        Net.on("boom", .json(["message": "Boom"], status: 500))
        await assertThrows(serverError("Boom")) { _ = try await self.api.send("boom") }

        Net.on("soft", .json(["success": false]))
        await assertThrows(serverError("")) { _ = try await self.api.send("soft") }

        Net.on("down", .offline)
        await assertThrows("network") { _ = try await self.api.send("down") }

        Net.on("plain", .notHTTP)
        await assertThrows("network") { _ = try await self.api.send("plain") }
    }

    func testRefreshRetriesWithNewToken() async throws {
        KeychainStore.save("R1")
        Net.on("me", .json([:], status: 401), .json(["user": ["id": 1]]))
        Net.on("refresh", .json(["access_token": "T2"], headers: ["Set-Cookie": "ap_refresh=R2; Path=/; HttpOnly"]))

        let json = try await api.send("me")
        XCTAssertEqual(json["user"]?.int("id"), 1)

        let refresh = try XCTUnwrap(Net.calls("refresh").first)
        XCTAssertEqual(refresh.httpMethod, "POST")
        XCTAssertEqual(refresh.value(forHTTPHeaderField: "Cookie"), "ap_refresh=R1")
        XCTAssertNil(refresh.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(Net.calls("me").last?.value(forHTTPHeaderField: "Authorization"), "Bearer T2")
        XCTAssertEqual(KeychainStore.read(), "R2")
    }

    func testRefreshRetriesOnConflict() async throws {
        Net.on("me", .json([:], status: 401), .ok)
        Net.on("refresh", .json([:], status: 409), .json(["access_token": "T"]))
        _ = try await api.send("me")
        XCTAssertEqual(Net.calls("refresh").count, 2)
        XCTAssertNil(Net.calls("refresh").first?.value(forHTTPHeaderField: "Cookie"))
    }

    func testRefreshFailureClearsSession() async {
        let failures: [Reply] = [
            .json([:], status: 401),
            .json(["success": false, "access_token": "x"]),
            .json(["success": true]),
            .json(["access_token": ""]),
        ]
        for failure in failures {
            await Net.reset()
            KeychainStore.save("R")
            Net.on("me", .json([:], status: 401))
            Net.on("refresh", failure)
            await assertThrows("unauthorized") { _ = try await self.api.send("me") }
            XCTAssertNil(KeychainStore.read())
        }
    }

    func testConcurrentRefreshRunsOnce() async throws {
        Net.on("me", .json([:], status: 401), .json([:], status: 401), .ok)
        Net.on("refresh", .json(["access_token": "T"], delay: 0.3))
        async let first = api.send("me")
        async let second = api.send("me")
        _ = try await (first, second)
        XCTAssertEqual(Net.calls("refresh").count, 1)
    }

    func testBytes() async throws {
        Net.on("qr", .text("<svg/>"))
        let data = try await api.bytes("qr")
        XCTAssertEqual(String(data: data, encoding: .utf8), "<svg/>")

        Net.on("qr2", .text("", status: 401), .text("ok"))
        Net.on("refresh", .json(["access_token": "T"]))
        let retried = try await api.bytes("qr2")
        XCTAssertEqual(String(data: retried, encoding: .utf8), "ok")

        Net.on("gone", .text("", status: 401))
        await assertThrows("unauthorized") { _ = try await self.api.bytes("gone", didRefresh: true) }

        Net.on("busy", .text("", status: 409))
        await assertThrows("conflict") { _ = try await self.api.bytes("busy") }

        Net.on("boom", .json(["error": "E"], status: 500))
        await assertThrows(serverError("E")) { _ = try await self.api.bytes("boom") }

        Net.on("raw", .text("<html>", status: 500))
        await assertThrows(serverError("")) { _ = try await self.api.bytes("raw") }
    }

    func testSetCookieHeader() async throws {
        Net.on("a", .json([:], headers: ["Set-Cookie": "ap_refresh=V1; Path=/"]))
        _ = try await api.send("a")
        XCTAssertEqual(KeychainStore.read(), "V1")

        Net.on("b", .json([:], headers: ["Set-Cookie": "ap_refresh=; Max-Age=0"]))
        _ = try await api.send("b")
        XCTAssertNil(KeychainStore.read())

        KeychainStore.save("K")
        Net.on("c", .json([:], headers: ["Set-Cookie": "other=1"]))
        _ = try await api.send("c")
        XCTAssertEqual(KeychainStore.read(), "K")
    }

    func testCookieStorage() async throws {
        Net.on("a", .ok)
        HTTPCookieStorage.shared.setCookie(try cookie("ap_refresh", "S1"))
        _ = try await api.send("a")
        XCTAssertEqual(KeychainStore.read(), "S1")

        HTTPCookieStorage.shared.setCookie(try cookie("ap_refresh", ""))
        _ = try await api.send("a")
        XCTAssertNil(KeychainStore.read())
    }

    func testEndSessionWithoutSessionSkipsRequest() async {
        await api.endSession()
        XCTAssertTrue(Net.calls("refresh/logout").isEmpty)
    }

    func testEndSessionWithRefreshOnly() async throws {
        Net.on("refresh/logout", .ok)
        KeychainStore.save("K")
        HTTPCookieStorage.shared.setCookie(try cookie("ap_refresh", "K"))
        HTTPCookieStorage.shared.setCookie(try cookie("other", "1"))

        await api.endSession()

        let logout = try XCTUnwrap(Net.calls("refresh/logout").first)
        XCTAssertEqual(logout.value(forHTTPHeaderField: "Cookie"), "ap_refresh=K")
        XCTAssertNil(logout.value(forHTTPHeaderField: "Authorization"))
        XCTAssertNil(KeychainStore.read())
        let names = HTTPCookieStorage.shared.cookies?.map(\.name) ?? []
        XCTAssertFalse(names.contains("ap_refresh"))
        XCTAssertTrue(names.contains("other"))
    }

    func testEndSessionWithToken() async throws {
        Net.on("refresh/logout", .ok)
        await api.adopt("T")
        await api.endSession()
        XCTAssertEqual(Net.calls("refresh/logout").first?.value(forHTTPHeaderField: "Authorization"), "Bearer T")
    }

    private func cookie(_ name: String, _ value: String) throws -> HTTPCookie {
        try XCTUnwrap(HTTPCookie(properties: [
            .name: name, .value: value, .domain: "wash.socialsave.cc", .path: "/",
        ]))
    }
}
```

### `AutopassTests/AppModelTests.swift`

```swift
import XCTest
@testable import Autopass

@MainActor
final class AppModelTests: XCTestCase {
    private var app: AppModel!

    override func setUp() async throws {
        await Net.reset()
        UserDefaults.standard.removeObject(forKey: "autopass.lang")
        app = AppModel()
    }

    override func tearDown() async throws {
        UserDefaults.standard.removeObject(forKey: "autopass.lang")
    }

    func testLanguage() {
        XCTAssertEqual(app.lang, "ka")
        app.setLang("en")
        XCTAssertEqual(UserDefaults.standard.string(forKey: "autopass.lang"), "en")
        XCTAssertEqual(app.text(.login), "Sign in")
        XCTAssertEqual(AppModel().lang, "en")
        UserDefaults.standard.set("de", forKey: "autopass.lang")
        XCTAssertEqual(AppModel().lang, "ka")
    }

    func testStatusText() {
        let map: [(Int, CopyKey)] = [(0, .pending), (1, .confirmed), (2, .cancelled), (3, .done), (4, .expired), (5, .moved)]
        for (code, key) in map {
            XCTAssertEqual(app.statusText(code), app.text(key))
        }
    }

    func testDescribe() {
        XCTAssertEqual(app.describe(APIError.network), app.text(.network))
        XCTAssertEqual(app.describe(APIError.conflict), app.text(.conflict))
        XCTAssertEqual(app.describe(APIError.resetRequired), app.text(.resetRequired))
        XCTAssertEqual(app.describe(APIError.server("")), app.text(.errorGeneric))
        XCTAssertEqual(app.describe(APIError.server("Boom")), "Boom")
        XCTAssertEqual(app.describe(CancellationError()), app.text(.errorGeneric))
        XCTAssertEqual(app.describe(APIError.unauthorized), app.text(.errorGeneric))
    }

    func testDescribeUnauthorizedWhenReadySignsOut() async throws {
        fill()
        XCTAssertEqual(app.describe(APIError.unauthorized), app.text(.sessionExpired))
        try await waitUntil { self.app.phase == .signedOut }
        assertCleared()
    }

    func testRestoreWithoutKeychainSignsOutOnce() async {
        await app.restore()
        XCTAssertEqual(app.phase, .signedOut)
        KeychainStore.save("R")
        await app.restore()
        XCTAssertEqual(app.phase, .signedOut)
        XCTAssertTrue(Net.calls("me").isEmpty)
    }

    func testRestoreForceReady() async {
        await app.restore()
        KeychainStore.save("R")
        Net.on("me", .json(["user": Fixture.user]))
        await app.restore(force: true)
        XCTAssertEqual(app.phase, .ready)
        XCTAssertEqual(app.user?.id, 7)
        XCTAssertEqual(Net.calls("me").count, 2)
    }

    func testRestoreWithoutUser() async {
        KeychainStore.save("R")
        Net.on("me", .json([:]))
        await app.restore()
        XCTAssertEqual(app.phase, .signedOut)
    }

    func testRestoreOffline() async {
        KeychainStore.save("R")
        Net.on("me", .offline)
        await app.restore()
        XCTAssertEqual(app.phase, .offline)
    }

    func testRestoreUnauthorized() async {
        KeychainStore.save("R")
        Net.on("me", .json([:], status: 401))
        Net.on("refresh", .json([:], status: 401))
        await app.restore()
        XCTAssertEqual(app.phase, .signedOut)
        XCTAssertNil(KeychainStore.read())
    }

    func testLoginWithUser() async throws {
        app.tab = 3
        Net.on("login", .json(["success": true, "access_token": "T", "user": Fixture.user]))
        try await app.login(phone: "995555000111", password: "secret")
        XCTAssertEqual(app.phase, .ready)
        XCTAssertEqual(app.tab, 0)
        XCTAssertEqual(app.user?.id, 7)
        let body = Net.body(Net.calls("login").first)
        XCTAssertEqual(body["phone"] as? String, "995555000111")
        XCTAssertEqual(body["password"] as? String, "secret")
        XCTAssertTrue(Net.calls("me").isEmpty)
    }

    func testLoginFetchesMe() async throws {
        Net.on("login", .json(["access_token": "T"]))
        Net.on("me", .json(["user": Fixture.user]))
        try await app.login(phone: "1", password: "2")
        XCTAssertEqual(app.user?.id, 7)
        XCTAssertEqual(app.phase, .ready)
    }

    func testLoginWithoutUserFails() async {
        Net.on("login", .json([:]))
        Net.on("me", .json([:]))
        await assertThrows(serverError(app.text(.errorGeneric))) {
            try await self.app.login(phone: "1", password: "2")
        }
    }

    func testFinishRegistration() async throws {
        Net.on("register/set_password", .json(["user": Fixture.user]))
        try await app.finishRegistration(setupToken: "S", password: "P")
        XCTAssertEqual(app.phase, .ready)
        let body = Net.body(Net.calls("register/set_password").first)
        XCTAssertEqual(body["setup_token"] as? String, "S")
        XCTAssertEqual(body["password"] as? String, "P")
    }

    func testLogout() async {
        fill()
        await APIClient.shared.adopt("T")
        Net.on("refresh/logout", .ok)
        await app.logout()
        assertCleared()
        XCTAssertEqual(Net.calls("refresh/logout").count, 1)
    }

    func testForceSignOut() async {
        fill()
        await app.forceSignOut()
        assertCleared()
    }

    func testReloadMeKeepsUserOnFailure() async {
        app.user = Account(JSON(Fixture.user))
        Net.on("me", .json(["error": "x"], status: 500))
        await app.reloadMe()
        XCTAssertEqual(app.user?.id, 7)
    }

    private func fill() {
        app.phase = .ready
        app.user = Account(JSON(Fixture.user))
        app.tab = 2
        app.draftBranchID = 3
        app.branches = [Branch(JSON(["id": 1]))!]
        app.cars = [Car(JSON(["id": 1]))!]
        app.visits = [Visit(JSON(["id": 1]))!]
        app.passes = [WashPass(JSON(["id": 1]))!]
        app.offers = [CatalogOffer(JSON(["id": 1]))!]
        app.vouchers = [Fixture.product()]
        app.tickets = [Fixture.product()]
        app.ownedVouchers = [OwnedVoucher(id: 1, voucherID: 1, name: "", code: "", photo: nil)]
        app.ownedTickets = [OwnedTicket(id: 1, name: "", qty: 1, photo: nil)]
        app.agenda = [Visit(JSON(["id": 1]))!]
    }

    private func assertCleared(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(app.phase, .signedOut, file: file, line: line)
        XCTAssertNil(app.user, file: file, line: line)
        XCTAssertEqual(app.tab, 0, file: file, line: line)
        XCTAssertNil(app.draftBranchID, file: file, line: line)
        XCTAssertTrue(app.branches.isEmpty && app.cars.isEmpty && app.visits.isEmpty && app.passes.isEmpty, file: file, line: line)
        XCTAssertTrue(app.offers.isEmpty && app.vouchers.isEmpty && app.tickets.isEmpty, file: file, line: line)
        XCTAssertTrue(app.ownedVouchers.isEmpty && app.ownedTickets.isEmpty && app.agenda.isEmpty, file: file, line: line)
    }
}
```

### `AutopassTests/DataStoreTests.swift`

```swift
import XCTest
@testable import Autopass

@MainActor
final class DataStoreTests: XCTestCase {
    private var app: AppModel!

    override func setUp() async throws {
        await Net.reset()
        UserDefaults.standard.removeObject(forKey: "autopass.lang")
        app = AppModel()
    }

    private var generic: String { serverError(app.text(.errorGeneric)) }

    func testLoadHome() async {
        Net.on("branches", .json(["branches": [["id": 1], ["name": "no id"]]]))
        Net.on("mycars", .json(["cars": [["id": 1]]]))
        Net.on("myappointments", .json([:]))
        Net.on("packages/my", .json(["packages": [["id": 1], ["id": 2]]]))
        let error = await app.loadHome()
        XCTAssertNil(error)
        XCTAssertEqual(app.branches.count, 1)
        XCTAssertEqual(app.cars.count, 1)
        XCTAssertEqual(app.visits.count, 0)
        XCTAssertEqual(app.passes.count, 2)
    }

    func testLoadHomeReportsFirstError() async {
        Net.on("branches", .json(["error": "B"], status: 500))
        Net.on("mycars", .json(["error": "C"], status: 500))
        Net.on("myappointments", .json(["appointments": []]))
        Net.on("packages/my", .json(["packages": []]))
        let error = await app.loadHome()
        XCTAssertEqual(error, "B")
    }

    func testLoadAgenda() async {
        Net.on("allrecords", .json(["appointments": [["id": 1], ["id": 2]]]))
        let error = await app.loadAgenda()
        XCTAssertNil(error)
        XCTAssertEqual(app.agenda.count, 2)
    }

    func testLoadOffers() async {
        Net.on("packages?carid=5", .json(["packages": [["id": 1]]]))
        let ok = await app.loadOffers(carID: 5)
        XCTAssertNil(ok)
        XCTAssertEqual(app.offers.count, 1)

        Net.on("packages?carid=6", .json(["error": "No"], status: 500))
        let failed = await app.loadOffers(carID: 6)
        XCTAssertEqual(failed, "No")
        XCTAssertTrue(app.offers.isEmpty)

        Net.on("packages?carid=7", .json([:]))
        _ = await app.loadOffers(carID: 7)
        XCTAssertTrue(app.offers.isEmpty)
    }

    func testLoadShop() async throws {
        Net.on("shop/home", .json([
            "vouchers": [
                ["id": 1, "name": "V", "price": 10, "count": 2, "owned": 0, "percent": 15,
                 "category": ["name": "Food"], "photo": "/a.png", "date_to": "2030-01-01",
                 "description": "d", "conditions": "t", "footer_text": "f", "footer_geo": "g"],
                ["id": 2, "deleted": true],
                ["id": 3, "percent": 0],
                ["name": "no id"],
            ],
            "tickets": [["id": 5, "name": "T", "price": 3, "percent": 50], ["id": 8]],
            "my_vouchers": [
                ["id": 11, "voucher_id": 1, "name": "V", "code": "C1"],
                ["voucher_id": 1, "code": "C2"],
                ["id": 13, "name": "", "code": ""],
            ],
            "my_tickets": [["ticket_id": 5, "qty": 4, "name": "T"], ["id": 6, "name": "Y"], ["name": "x"]],
        ]))

        let error = await app.loadShop()
        XCTAssertNil(error)

        XCTAssertEqual(app.vouchers.map(\.id), [1, 3])
        let voucher = try XCTUnwrap(app.vouchers.first)
        XCTAssertEqual(voucher.badge, "-15%")
        XCTAssertEqual(voucher.category, "Food")
        XCTAssertEqual(voucher.photo?.absoluteString, "https://wash.socialsave.cc/a.png")
        XCTAssertEqual(voucher.owned, 2)
        XCTAssertEqual(voucher.left, 0)
        XCTAssertEqual(voucher.ends, "2030-01-01")
        XCTAssertEqual(voucher.detail, "d")
        XCTAssertEqual(voucher.terms, "t")
        XCTAssertEqual(voucher.footer, "f")
        XCTAssertEqual(voucher.map, "g")
        XCTAssertEqual(app.vouchers[1].badge, "")
        XCTAssertEqual(app.vouchers[1].owned, 0)

        XCTAssertEqual(app.ownedVouchers.map(\.id), [11, 1])
        XCTAssertEqual(app.ownedVouchers.map(\.voucherID), [1, 1])

        XCTAssertEqual(app.ownedTickets.map(\.id), [5, 6])
        XCTAssertEqual(app.ownedTickets.map(\.qty), [4, 1])
        XCTAssertEqual(app.tickets.map(\.owned), [4, 0])
        XCTAssertEqual(app.tickets.first?.badge, "")
        XCTAssertEqual(app.tickets.first?.kind, "ticket")
    }

    func testLoadShopEmptyAndFailure() async {
        Net.on("shop/home", .json([:]))
        let empty = await app.loadShop()
        XCTAssertNil(empty)
        XCTAssertTrue(app.vouchers.isEmpty && app.tickets.isEmpty && app.ownedVouchers.isEmpty && app.ownedTickets.isEmpty)

        Net.on("shop/home", .offline)
        let failed = await app.loadShop()
        XCTAssertEqual(failed, app.text(.network))
    }

    func testBook() async throws {
        Net.on("appointments/add", .ok)
        Net.on("myappointments", .json(["appointments": [["id": 1]]]))
        try await app.book(branch: 1, service: 2, car: 3, date: "2026-10-17", time: "10:00")
        let body = Net.body(Net.calls("appointments/add").first)
        XCTAssertEqual(body["car_wash_id"] as? Int, 1)
        XCTAssertEqual(body["service_id"] as? Int, 2)
        XCTAssertEqual(body["car_id"] as? Int, 3)
        XCTAssertEqual(body["date"] as? String, "2026-10-17")
        XCTAssertEqual(body["time"] as? String, "10:00")
        XCTAssertEqual(app.visits.count, 1)
    }

    func testCancelVisitAndRemovePass() async throws {
        app.visits = [Visit(JSON(["id": 1]))!, Visit(JSON(["id": 2]))!]
        app.passes = [WashPass(JSON(["id": 1]))!, WashPass(JSON(["id": 2]))!]
        Net.on("appointments/1/remove", .ok)
        Net.on("packages/2/remove", .ok)

        try await app.cancelVisit(1)
        try await app.removePass(2)

        XCTAssertEqual(app.visits.map(\.id), [2])
        XCTAssertEqual(app.passes.map(\.id), [1])
        XCTAssertEqual(Net.calls("appointments/1/remove").first?.httpMethod, "DELETE")
        XCTAssertEqual(Net.calls("packages/2/remove").first?.httpMethod, "DELETE")
    }

    func testBuyPackage() async throws {
        Net.on("packages/buy", .json(["url": "https://pay.ge/1"]))
        let url = try await app.buyPackage(carID: 1, washes: 8, month: 3, renewal: true)
        XCTAssertEqual(url.absoluteString, "https://pay.ge/1")
        let body = Net.body(Net.calls("packages/buy").first)
        XCTAssertEqual(body["car_id"] as? Int, 1)
        XCTAssertEqual(body["number_of_washes"] as? Int, 8)
        XCTAssertEqual(body["sub_term"] as? Int, 3)
        XCTAssertEqual(body["renewal"] as? Bool, true)

        Net.on("packages/buy", .json(["url": "http://pay.ge/1"]))
        await assertThrows(generic) { _ = try await self.app.buyPackage(carID: 1, washes: 8, month: 3, renewal: false) }

        Net.on("packages/buy", .json([:]))
        await assertThrows(generic) { _ = try await self.app.buyPackage(carID: 1, washes: 8, month: 3, renewal: false) }
    }

    func testQR() async throws {
        Net.on("packages/3/qr", .text("<svg></svg>"))
        let svg = try await app.qrSVG(passID: 3)
        XCTAssertEqual(svg, "<svg></svg>")

        Net.on("packages/4/qr", .text("nope"))
        await assertThrows(generic) { _ = try await self.app.qrSVG(passID: 4) }

        Net.on("packages/5/qr", Reply(body: Data([0xFF, 0xFE])))
        await assertThrows(generic) { _ = try await self.app.qrSVG(passID: 5) }
    }

    func testCars() async throws {
        Net.on("mycars/add", .ok)
        Net.on("mycars", .json(["cars": [["id": 1], ["id": 2]]]))

        try await app.addCar(plate: "AA123BB", brand: "Toyota", model: "Prius", year: 2020)
        let first = Net.body(Net.calls("mycars/add").first)
        XCTAssertEqual(first["plate"] as? String, "AA123BB")
        XCTAssertEqual(first["brand_name"] as? String, "Toyota")
        XCTAssertEqual(first["model_name"] as? String, "Prius")
        XCTAssertEqual(first["year"] as? Int, 2020)
        XCTAssertEqual(app.cars.count, 2)

        try await app.addCar(plate: "BB", brand: "", model: "", year: nil)
        XCTAssertNil(Net.body(Net.calls("mycars/add").last)["year"])

        Net.on("mycars/1/remove", .ok)
        try await app.removeCar(1)
        XCTAssertEqual(app.cars.map(\.id), [2])
        XCTAssertEqual(Net.calls("mycars/1/remove").first?.httpMethod, "DELETE")
    }

    func testSaveProfile() async throws {
        Net.on("me/edit", .ok)
        Net.on("me", .json(["user": Fixture.user]))

        try await app.saveProfile(name: "N", surname: "S", sex: "male")
        let full = Net.body(Net.calls("me/edit").first)
        XCTAssertEqual(full["name"] as? String, "N")
        XCTAssertEqual(full["surname"] as? String, "S")
        XCTAssertEqual(full["sex"] as? String, "male")
        XCTAssertEqual(app.user?.id, 7)

        try await app.saveProfile(name: "", surname: "", sex: "other")
        XCTAssertTrue(Net.body(Net.calls("me/edit").last).isEmpty)

        try await app.saveProfile(name: "", surname: "", sex: "female")
        XCTAssertEqual(Net.body(Net.calls("me/edit").last)["sex"] as? String, "female")
    }

    func testDeleteAccount() async throws {
        app.phase = .ready
        Net.on("account/delete", .ok)
        try await app.deleteAccount()
        XCTAssertEqual(Net.calls("account/delete").first?.httpMethod, "POST")
        XCTAssertEqual(app.phase, .signedOut)
    }

    func testBuyVoucherAndTicket() async throws {
        Net.on("vouchers/buy", .ok)
        Net.on("tickets/buy", .ok)
        Net.on("me", .json(["user": Fixture.user]))
        Net.on("shop/home", .json([:]))

        try await app.buyVoucher(4, qty: 2)
        let voucher = Net.body(Net.calls("vouchers/buy").first)
        XCTAssertEqual(voucher["voucher_id"] as? Int, 4)
        XCTAssertEqual(voucher["qty"] as? Int, 2)

        try await app.buyTicket(5, qty: 3)
        let ticket = Net.body(Net.calls("tickets/buy").first)
        XCTAssertEqual(ticket["ticket_id"] as? Int, 5)
        XCTAssertEqual(ticket["qty"] as? Int, 3)

        XCTAssertEqual(app.user?.id, 7)
        XCTAssertEqual(Net.calls("shop/home").count, 2)
    }

    func testTransactionsAndReferrals() async throws {
        Net.on("transactions", .json(["transactions": [["id": 1, "amount": 5], ["amount": 1]]]))
        let transactions = try await app.loadTransactions()
        XCTAssertEqual(transactions.map(\.id), [1])

        Net.on("transactions", .json([:]))
        let none = try await app.loadTransactions()
        XCTAssertTrue(none.isEmpty)

        Net.on("referrals/list", .json(["referrals": [["id": 1, "name": "A"]]]))
        let referrals = try await app.loadReferrals()
        XCTAssertEqual(referrals.map(\.name), ["A"])
        XCTAssertEqual(Net.calls("referrals/list").first?.httpMethod, "POST")

        Net.on("referrals/list", .json([:]))
        let empty = try await app.loadReferrals()
        XCTAssertTrue(empty.isEmpty)
    }

    func testReferralLink() async throws {
        Net.on("me/get-referral-link", .json(["referral_link": "https://r.ge/1"]))
        let link = try await app.referralLink()
        XCTAssertEqual(link, "https://r.ge/1")

        Net.on("me/get-referral-link", .json(["referral_link": ""]))
        await assertThrows(generic) { _ = try await self.app.referralLink() }

        Net.on("me/get-referral-link", .json([:]))
        await assertThrows(generic) { _ = try await self.app.referralLink() }
    }

    func testBuyPoints() async throws {
        Net.on("points/buy", .json(["url": "https://pay.ge/p"]))
        let url = try await app.buyPoints(100)
        XCTAssertEqual(url.absoluteString, "https://pay.ge/p")
        XCTAssertEqual(Net.body(Net.calls("points/buy").first)["amount"] as? Int, 100)

        Net.on("points/buy", .json(["url": "ftp://pay.ge"]))
        await assertThrows(generic) { _ = try await self.app.buyPoints(1) }
    }

    func testScanner() async throws {
        Net.on("checkqr/A%20B", .json(["approve_token": "t", "package": ["id": 9]]))
        let hit = try await app.readQR("A B")
        XCTAssertEqual(hit.packageID, 9)
        XCTAssertEqual(hit.token, "t")

        Net.on("checkqr/BAD", .json([:]))
        await assertThrows(generic) { _ = try await self.app.readQR("BAD") }

        Net.on("package/9/approve", .ok)
        try await app.approve(hit)
        let approve = Net.calls("package/9/approve").first
        XCTAssertEqual(approve?.httpMethod, "POST")
        XCTAssertEqual(Net.body(approve)["approve_token"] as? String, "t")
    }
}
```

---

## 3. გაშვების სკრიპტი — `run_tests.sh` (პროექტის root-ში)

```bash
#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

RESULT="build/AutopassTests.xcresult"
UDID="${UDID:-$(xcrun simctl list devices available | grep -E '^\s+iPhone' | head -1 | grep -oE '[0-9A-F-]{36}')}"

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl keychain "$UDID" reset
rm -rf "$RESULT"
mkdir -p build

xcodebuild test \
  -project Autopass.xcodeproj \
  -scheme Autopass \
  -destination "id=$UDID" \
  -enableCodeCoverage YES \
  -parallel-testing-enabled NO \
  -resultBundlePath "$RESULT" \
  -quiet

xcrun xccov view --report --json "$RESULT" > build/coverage.json

python3 - "$RESULT" <<'PY'
import json, subprocess, sys

result = sys.argv[1]
logic = {
    "APIClient.swift": 97.0,
    "AppModel.swift": 100.0,
    "DataStore.swift": 100.0,
    "JSONValue.swift": 100.0,
    "KeychainStore.swift": 100.0,
    "Models.swift": 100.0,
    "Copy.swift": 100.0,
}

data = json.load(open("build/coverage.json"))
failed = False
for target in data["targets"]:
    if not target["name"].startswith("Autopass.app"):
        continue
    for item in sorted(target["files"], key=lambda f: f["name"]):
        name, pct = item["name"], item["lineCoverage"] * 100
        need = logic.get(name)
        tag = "LOGIC" if need is not None else "UI   "
        print(f"{tag} {pct:6.2f}%  {name}")
        if need is not None and pct < 100:
            out = subprocess.run(["xcrun", "xccov", "view", "--archive", "--file", item["path"], result],
                                 capture_output=True, text=True).stdout
            missed = [l.split(":")[0].strip() for l in out.splitlines() if l.strip().endswith(": 0")]
            print(f"        uncovered lines: {', '.join(missed)}")
            if pct < need:
                failed = True

print("\nRESULT:", "FAIL" if failed else "PASS")
sys.exit(1 if failed else 0)
PY
```

გაშვება:

```bash
chmod +x run_tests.sh
./run_tests.sh
```

კონკრეტულ სიმულატორზე: `UDID=<simulator-id> ./run_tests.sh`.

---

## 4. შენიშვნები

- `xcrun simctl keychain ... reset` აუცილებელია: თუ სიმულატორის keychain-ში დარჩა `ap_refresh`, აპი გაშვებისას `APIClient.shared`-ს mock-მდე შექმნის და `Net.reset()` შეჩერდება შეტყობინებით.
- ტესტები ერთმანეთის მიყოლებით უნდა გაეშვას (`-parallel-testing-enabled NO`), რადგან `APIClient.shared`, keychain და cookie storage საერთოა.
- თუ ახალ `CopyKey`-ს დაამატებ, ჩაამატე `CopyTests.keys`-შიც, თორემ `Copy.swift` 100%-ს ვერ მიაღწევს.
