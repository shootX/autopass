import Foundation

struct JSON: @unchecked Sendable {
    let raw: Any

    init(_ raw: Any) {
        self.raw = raw
    }

    static func parse(_ data: Data) throws -> JSON {
        if data.isEmpty { return JSON([String: Any]()) }
        return JSON(try JSONSerialization.jsonObject(with: data))
    }

    var dictionary: [String: Any] { raw as? [String: Any] ?? [:] }
    var list: [Any] { raw as? [Any] ?? [] }
    var array: [JSON] { list.map(JSON.init) }

    subscript(_ key: String) -> JSON? {
        guard let value = dictionary[key], !(value is NSNull) else { return nil }
        return JSON(value)
    }

    func string(_ key: String) -> String? { self[key]?.string }
    func int(_ key: String) -> Int? { self[key]?.int }
    func double(_ key: String) -> Double? { self[key]?.double }
    func bool(_ key: String) -> Bool? { self[key]?.bool }

    var string: String? {
        if let value = raw as? String { return value }
        if let value = raw as? NSNumber, CFGetTypeID(value) != CFBooleanGetTypeID() {
            return value.stringValue
        }
        return nil
    }

    var int: Int? {
        if let value = raw as? Int { return value }
        if let value = raw as? NSNumber, CFGetTypeID(value) != CFBooleanGetTypeID() {
            return value.intValue
        }
        if let value = raw as? String { return Int(value) }
        return nil
    }

    var double: Double? {
        if let value = raw as? Double { return value }
        if let value = raw as? NSNumber, CFGetTypeID(value) != CFBooleanGetTypeID() {
            return value.doubleValue
        }
        if let value = raw as? String { return Double(value) }
        return nil
    }

    var bool: Bool? {
        if let value = raw as? Bool { return value }
        if let value = raw as? NSNumber, CFGetTypeID(value) == CFBooleanGetTypeID() { return value.boolValue }
        return nil
    }

    var failureText: String? {
        if let text = self["error"]?.string, !text.isEmpty { return text }
        if let object = self["error"]?.dictionary, let text = JSON.firstText(object) { return text }
        if let object = self["errors"]?.dictionary, let text = JSON.firstText(object) { return text }
        if let object = self["message"]?.dictionary, let text = JSON.firstText(object) { return text }
        if let text = self["message"]?.string, !text.isEmpty { return text }
        return nil
    }

    private static func firstText(_ object: [String: Any]) -> String? {
        for value in object.values {
            if let text = value as? String, !text.isEmpty { return text }
            if let items = value as? [Any] {
                for item in items {
                    if let text = item as? String, !text.isEmpty { return text }
                }
            }
        }
        return nil
    }
}
