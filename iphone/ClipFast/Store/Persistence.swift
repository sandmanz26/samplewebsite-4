import Foundation

/// JSON files in the shared App Group container.
///
/// Plain files rather than Core Data: the data set is small, the share
/// extension writes to it from another process, and a readable file is easy to
/// inspect or back up.
enum Persistence {
    static var historyURL: URL { AppGroup.containerURL.appendingPathComponent("history.json") }
    static var snippetsURL: URL { AppGroup.containerURL.appendingPathComponent("snippets.json") }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    static func load<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(type, from: data)
    }

    static func save<T: Encodable>(_ value: T, to url: URL) {
        guard let data = try? encoder.encode(value) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
