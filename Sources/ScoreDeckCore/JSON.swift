import Foundation

/// A JSON document that can be changed in place by the patches ESPN pushes.
public enum JSON: Sendable, Equatable {
    case null, bool(Bool), number(Double), string(String), array([JSON]), object([String: JSON])

    public init(_ data: Data) throws {
        guard let any = try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) else { throw FetchError.badData }
        self.init(any: any)
    }
    private init(any: Any) {
        switch any {
        case let value as [String: Any]: self = .object(value.mapValues(JSON.init(any:)))
        case let value as [Any]: self = .array(value.map(JSON.init(any:)))
        case let value as String: self = .string(value)
        case let value as NSNumber: self = CFGetTypeID(value) == CFBooleanGetTypeID() ? .bool(value.boolValue) : .number(value.doubleValue)
        default: self = .null
        }
    }

    public subscript(key: String) -> JSON { if case .object(let o) = self { o[key] ?? .null } else { .null } }
    public subscript(index: Int) -> JSON { if case .array(let a) = self, a.indices.contains(index) { a[index] } else { .null } }
    public var array: [JSON] { if case .array(let a) = self { a } else { [] } }
    public var object: [String: JSON] { if case .object(let o) = self { o } else { [:] } }
    public var string: String? {
        switch self {
        case .string(let s): s
        case .number(let n): n == n.rounded() && abs(n) < 1e15 ? String(Int(n)) : String(n)
        default: nil
        }
    }
    /// The feed sends numbers both as numbers and as text.
    public var double: Double? {
        switch self { case .number(let n): n; case .string(let s): Double(s); default: nil }
    }
    public var int: Int? { double.flatMap { abs($0) < 1e15 ? Int($0) : nil } }
    public var bool: Bool { switch self { case .bool(let b): b; case .number(let n): n != 0; case .string(let s): s == "true" || s == "1"; default: false } }

    // MARK: Patching (RFC 6902)

    /// Throws when a change does not fit, which means the copy has drifted and must be fetched again.
    public mutating func apply(patch: JSON) throws {
        for change in patch.array {
            guard let op = change["op"].string, let path = change["path"].string else { throw FetchError.badData }
            let keys = path.split(separator: "/", omittingEmptySubsequences: false).dropFirst()
                .map { String($0).replacing("~1", with: "/").replacing("~0", with: "~") } as [String]
            switch op {
            case "add", "replace", "remove":
                if keys.isEmpty { self = change["value"] } else { try edit(keys[...], op: op, value: change["value"]) }
            case "test": continue
            case "move", "copy":
                let from = (change["from"].string ?? "").split(separator: "/", omittingEmptySubsequences: false).dropFirst().map(String.init)
                let value = from.reduce(self) { node, key in Int(key).flatMap { index in if case .array = node { node[index] } else { nil } } ?? node[key] }
                if op == "move", !from.isEmpty { try edit(from[...], op: "remove", value: .null) }
                if !keys.isEmpty { try edit(keys[...], op: "add", value: value) }
            default: throw FetchError.badData
            }
        }
    }
    private mutating func edit(_ keys: ArraySlice<String>, op: String, value: JSON) throws {
        let key = keys.first!, rest = keys.dropFirst()
        switch self {
        case .object(var object):
            self = .null // release the shared copy so the edit happens in place
            defer { self = .object(object) }
            if rest.isEmpty { object[key] = op == "remove" ? nil : value; return }
            guard var child = object.removeValue(forKey: key) else { throw FetchError.badData }
            defer { object[key] = child }
            try child.edit(rest, op: op, value: value)
        case .array(var array):
            self = .null
            defer { self = .array(array) }
            let index = key == "-" ? array.count : Int(key) ?? -1
            guard index >= 0, index < array.count || (rest.isEmpty && op == "add" && index == array.count) else { throw FetchError.badData }
            if rest.isEmpty {
                switch op { case "add": array.insert(value, at: index); case "remove": array.remove(at: index); default: array[index] = value }
            } else {
                try array[index].edit(rest, op: op, value: value)
            }
        default: throw FetchError.badData
        }
    }
}
