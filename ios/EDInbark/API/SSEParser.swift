import Foundation

struct SSEMessage: Equatable {
    var event: String
    var data: String
}

/// Server-sent events parser (https://html.spec.whatwg.org/multipage/server-sent-events.html),
/// fed byte by byte. `URLSession.AsyncBytes.lines` can't be used: it skips the empty
/// lines that end an event.
struct SSEParser {
    private var line: [UInt8] = []
    private var event: String?
    private var data: [String] = []

    /// Returns a message when `byte` completes one
    mutating func feed(_ byte: UInt8) -> SSEMessage? {
        switch byte {
        case 0x0A: // \n
            let text = String(decoding: line, as: UTF8.self)
            line.removeAll(keepingCapacity: true)
            return process(text)
        case 0x0D: // \r (of \r\n)
            return nil
        default:
            line.append(byte)
            return nil
        }
    }

    private mutating func process(_ line: String) -> SSEMessage? {
        if line.isEmpty {
            defer {
                event = nil
                data = []
            }
            guard !data.isEmpty else { return nil }
            return SSEMessage(event: event ?? "message", data: data.joined(separator: "\n"))
        }
        if line.hasPrefix(":") {
            return nil // comment / keep-alive
        }

        let field: Substring
        var value: Substring
        if let colon = line.firstIndex(of: ":") {
            field = line[..<colon]
            value = line[line.index(after: colon)...]
            if value.hasPrefix(" ") { value = value.dropFirst() }
        } else {
            field = Substring(line)
            value = ""
        }

        switch field {
        case "event": event = String(value)
        case "data": data.append(String(value))
        default: break // id, retry
        }
        return nil
    }
}
