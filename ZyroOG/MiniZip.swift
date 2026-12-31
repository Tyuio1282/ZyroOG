
import Foundation
import Compression

struct ZipEntry {
    let path: String
    let method: UInt16
    let crc: UInt32
    let compSize: UInt64
    let size: UInt64
    let localOffset: UInt64
    let dosTime: UInt16
    let dosDate: UInt16
}

enum ZipError: Error, LocalizedError {
    case corrupt(String)
    case unsupported(String)

    var errorDescription: String? {
        switch self {
        case .corrupt(let message):
            return "Bad IPA: \(message)"
        case .unsupported(let message):
            return "Unsupported: \(message)"
        }
    }
}

func le16(_ bytes: [UInt8], _ offset: Int) -> UInt16 {
    UInt16(bytes[offset]) |
    (UInt16(bytes[offset + 1]) << 8)
}

func le32(_ bytes: [UInt8], _ offset: Int) -> UInt32 {
    UInt32(bytes[offset]) |
    (UInt32(bytes[offset + 1]) << 8) |
    (UInt32(bytes[offset + 2]) << 16) |
    (UInt32(bytes[offset + 3]) << 24)
}

extension Data {
    mutating func put16(_ value: UInt16) {
        append(UInt8(value & 0xff))
        append(UInt8(value >> 8))
    }

    mutating func put32(_ value: UInt32) {
        append(UInt8(value & 0xff))
        append(UInt8((value >> 8) & 0xff))
        append(UInt8((value >> 16) & 0xff))
        append(UInt8((value >> 24) & 0xff))
    }
}

enum MiniZip {

    static func list(_ url: URL) throws -> [ZipEntry] {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        let total = try handle.seekToEnd()

        guard total >= 22 else {
            throw ZipError.corrupt("File is too small.")
        }

        let tailLength = Int(min(total, 70_000))

        try handle.seek(toFileOffset: total - UInt64(tailLength))

        let tail = [UInt8](
            try handle.read(upToCount: tailLength) ?? Data()
        )

        guard tail.count >= 22 else {
            throw ZipError.corrupt("Incomplete ZIP footer.")
        }

        var end = tail.count - 22

        while end >= 0 {
            if end + 4 <= tail.count,
               le32(tail, end) == 0x06054B50 {
                break
            }
            end -= 1
        }

        guard end >= 0, end + 22 <= tail.count else {
            throw ZipError.corrupt("Missing ZIP directory.")
        }

        let disk = le16(tail, end + 4)
        let centralDisk = le16(tail, end + 6)
        let diskCount = le16(tail, end + 8)
        let count = Int(le16(tail, end + 10))
        let centralSize = Int(le32(tail, end + 12))
        let centralOffset = UInt64(le32(tail, end + 16))

        guard disk == 0, centralDisk == 0, diskCount == UInt16(count) else {
            throw ZipError.unsupported("Multi-disk ZIP files.")
        }

        guard centralOffset != 0xFFFF_FFFF,
              centralSize != 0xFFFF_FFFF,
              count != 0xFFFF else {
            throw ZipError.unsupported("ZIP64 archives.")
        }

        guard centralOffset + UInt64(centralSize) <= total else {
            throw ZipError.corrupt("Central directory outside file.")
        }

        try handle.seek(toFileOffset: centralOffset)

        let centralData =
            try handle.read(upToCount: centralSize) ?? Data()

        let central = [UInt8](centralData)

        guard central.count == centralSize else {
            throw ZipError.corrupt("Incomplete central directory.")
        }

        var position = 0
        var result: [ZipEntry] = []

        result.reserveCapacity(count)

        for _ in 0..<count {

            guard position + 46 <= central.count,
                  le32(central, position) == 0x02014B50 else {
                throw ZipError.corrupt("Invalid central directory entry.")
            }

            let flags = le16(central, position + 8)
            let method = le16(central, position + 10)

            guard flags & 0x0001 == 0 else {
                throw ZipError.unsupported("Encrypted ZIP entry.")
            }

            guard method == 0 || method == 8 else {
                throw ZipError.unsupported(
                    "Compression method \(method)."
                )
            }

            let time = le16(central, position + 12)
            let date = le16(central, position + 14)
            let crc = le32(central, position + 16)

            let compressed = UInt64(
                le32(central, position + 20)
            )

            let size = UInt64(
                le32(central, position + 24)
            )

            let nameLength = Int(
                le16(central, position + 28)
            )

            let extraLength = Int(
                le16(central, position + 30)
            )

            let commentLength = Int(
                le16(central, position + 32)
            )

            let localOffset = UInt64(
                le32(central, position + 42)
            )

            let endPosition =
                position + 46 +
                nameLength +
                extraLength +
                commentLength

            guard endPosition <= central.count else {
                throw ZipError.corrupt("Invalid ZIP entry lengths.")
            }

            let nameStart = position + 46
            let nameEnd = nameStart + nameLength

            let name = String(
                decoding: central[nameStart..<nameEnd],
                as: UTF8.self
            )

            guard !name.isEmpty else {
                throw ZipError.corrupt("Empty ZIP entry name.")
            }

            result.append(
                ZipEntry(
                    path: name,
                    method: method,
                    crc: crc,
                    compSize: compressed,
                    size: size,
                    localOffset: localOffset,
                    dosTime: time,
                    dosDate: date
                )
            )

            position = endPosition
        }

        return result
    }

    static func readData(
        _ url: URL,
        entry: ZipEntry,
        cap: Int = 32 << 20
    ) throws -> Data {

        guard cap >= 0 else {
            throw ZipError.corrupt("Invalid read limit.")
        }

        guard entry.compSize <= UInt64(cap),
              entry.size <= UInt64(cap) else {
            throw ZipError.unsupported(
                "Entry exceeds read limit: \(entry.path)"
            )
        }

        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        try handle.seek(toFileOffset: entry.localOffset)

        let header = [
            UInt8
        ](
            try handle.read(upToCount: 30) ?? Data()
        )

        guard header.count == 30,
              le32(header, 0) == 0x04034B50 else {
            throw ZipError.corrupt(
                "Invalid local header: \(entry.path)"
            )
        }

        let localMethod = le16(header, 8)
        let nameLength = UInt64(le16(header, 26))
        let extraLength = UInt64(le16(header, 28))

        guard localMethod == entry.method else {
            throw ZipError.corrupt("ZIP method mismatch.")
        }

        let dataOffset =
            entry.localOffset + 30 +
            nameLength + extraLength

        try handle.seek(toFileOffset: dataOffset)

        let raw = try handle.read(
            upToCount: Int(entry.compSize)
        ) ?? Data()

        guard raw.count == Int(entry.compSize) else {
            throw ZipError.corrupt(
                "Incomplete data: \(entry.path)"
            )
        }

        let output: Data

        switch entry.method {
        case 0:
            output = raw

        case 8:
            output = try inflate(
                raw,
                expected: Int(entry.size)
            )

        default:
            throw ZipError.unsupported(
                "Compression method \(entry.method)."
            )
        }

        guard output.count == Int(entry.size) else {
            throw ZipError.corrupt("Incorrect uncompressed size.")
        }

        guard crc32(output) == entry.crc else {
            throw ZipError.corrupt(
                "CRC check failed: \(entry.path)"
            )
        }

        return output
    }

    static func inflate(
        _ source: Data,
        expected: Int
    ) throws -> Data {

        guard expected >= 0 else {
            throw ZipError.corrupt("Invalid output size.")
        }

        if expected == 0 {
            return Data()
        }

        var output = Data(count: expected)

        let decoded = source.withUnsafeBytes { sourceBytes in
            output.withUnsafeMutableBytes { outputBytes in

                guard let sourcePointer =
                    sourceBytes.bindMemory(to: UInt8.self).baseAddress,
                      let outputPointer =
                    outputBytes.bindMemory(to: UInt8.self).baseAddress else {
                    return 0
                }

                return compression_decode_buffer(
                    outputPointer,
                    expected,
                    sourcePointer,
                    source.count,
                    nil,
                    COMPRESSION_ZLIB
                )
            }
        }

        guard decoded == expected else {
            throw ZipError.corrupt(
                "Decompression failed: \(decoded)/\(expected)"
            )
        }

        return output
    }

    static func deflate(_ source: Data) throws -> Data {

        if source.isEmpty {
            return Data()
        }

        let capacity =
            source.count + 65_536 + source.count / 1024

        var output = Data(count: capacity)

        let encoded = source.withUnsafeBytes { sourceBytes in
            output.withUnsafeMutableBytes { outputBytes in

                guard let sourcePointer =
                    sourceBytes.bindMemory(to: UInt8.self).baseAddress,
                      let outputPointer =
                    outputBytes.bindMemory(to: UInt8.self).baseAddress else {
                    return 0
                }

                return compression_encode_buffer(
                    outputPointer,
                    capacity,
                    sourcePointer,
                    source.count,
                    nil,
                    COMPRESSION_ZLIB
                )
            }
        }

        guard encoded > 0 else {
            throw ZipError.unsupported("Compression failed.")
        }

        output.count = encoded
        return output
    }

    static let crcTable: [UInt32] = (0..<256).map { index in
        var value = UInt32(index)

        for _ in 0..<8 {
            value = (value & 1) != 0
                ? 0xEDB88320 ^ (value >> 1)
                : value >> 1
        }

        return value
    }

    static func crc32(_ data: Data) -> UInt32 {
        var value: UInt32 = 0xFFFFFFFF

        for byte in data {
            value =
                crcTable[Int((value ^ UInt32(byte)) & 0xFF)] ^
                (value >> 8)
        }

        return value ^ 0xFFFFFFFF
    }

    static func repack(
        from source: URL,
        to destination: URL,
        modify: [String: Data],
        add: [String: Data]
    ) throws {

        let entries = try list(source)
        let manager = FileManager.default

        try? manager.removeItem(at: destination)

        guard manager.createFile(
            atPath: destination.path,
            contents: nil
        ) else {
            throw ZipError.corrupt("Could not create output IPA.")
        }

        let output = try FileHandle(forWritingTo: destination)
        defer { try? output.close() }

        let input = try FileHandle(forReadingFrom: source)
        defer { try? input.close() }

        var offset: UInt64 = 0
        var central = Data()
        var count = 0

        func emit(
            _ name: String,
            _ method: UInt16,
            _ crc: UInt32,
            _ compressed: UInt64,
            _ size: UInt64,
            _ time: UInt16,
            _ date: UInt16,
            data: Data? = nil,
            copy: (UInt64, UInt64)? = nil
        ) throws {

            let nameBytes = Array(name.utf8)

            guard nameBytes.count <= Int(UInt16.max) else {
                throw ZipError.unsupported("ZIP filename too long.")
            }

            guard compressed <= UInt64(UInt32.max),
                  size <= UInt64(UInt32.max),
                  offset <= UInt64(UInt32.max) else {
                throw ZipError.unsupported("ZIP64 output required.")
            }

            var local = Data()

            local.put32(0x04034B50)
            local.put16(20)
            local.put16(0x0800)
            local.put16(method)
            local.put16(time)
            local.put16(date)
            local.put32(crc)
            local.put32(UInt32(compressed))
            local.put32(UInt32(size))
            local.put16(UInt16(nameBytes.count))
            local.put16(0)
            local.append(contentsOf: nameBytes)

            let localOffset = offset

            try output.write(contentsOf: local)
            offset += UInt64(local.count)

            if let data {
                try output.write(contentsOf: data)
                offset += UInt64(data.count)

            } else if let copy, copy.1 > 0 {

                try input.seek(toFileOffset: copy.0)

                var remaining = copy.1

                while remaining > 0 {

                    let amount = Int(min(remaining, 1 << 20))

                    let chunk = try input.read(
                        upToCount: amount
                    ) ?? Data()

                    guard !chunk.isEmpty else {
                        throw ZipError.corrupt(
                            "Short ZIP entry: \(name)"
                        )
                    }

                    try output.write(contentsOf: chunk)

                    remaining -= UInt64(chunk.count)
                }

                offset += copy.1
            }

            guard localOffset <= UInt64(UInt32.max) else {
                throw ZipError.unsupported("ZIP64 output required.")
            }

            var record = Data()

            record.put32(0x02014B50)
            record.put16(20)
            record.put16(20)
            record.put16(0x0800)
            record.put16(method)
            record.put16(time)
            record.put16(date)
            record.put32(crc)
            record.put32(UInt32(compressed))
            record.put32(UInt32(size))
            record.put16(UInt16(nameBytes.count))
            record.put16(0)
            record.put16(0)
            record.put16(0)
            record.put16(0)
            record.put32(0)
            record.put32(UInt32(localOffset))
            record.append(contentsOf: nameBytes)

            central.append(record)
            count += 1
        }

        for entry in entries {

            if let replacement = modify[entry.path] {

                let compressed = try deflate(replacement)

                try emit(
                    entry.path,
                    8,
                    crc32(replacement),
                    UInt64(compressed.count),
                    UInt64(replacement.count),
                    entry.dosTime,
                    entry.dosDate,
                    data: compressed
                )

                continue
            }

            try input.seek(
                toFileOffset: entry.localOffset
            )

            let header = [
                UInt8
            ](
                try input.read(upToCount: 30) ?? Data()
            )

            guard header.count == 30,
                  le32(header, 0) == 0x04034B50 else {
                throw ZipError.corrupt(
                    "Invalid local header: \(entry.path)"
                )
            }

            let nameLength = UInt64(le16(header, 26))
            let extraLength = UInt64(le16(header, 28))

            let dataOffset =
                entry.localOffset + 30 +
                nameLength + extraLength

            try emit(
                entry.path,
                entry.method,
                entry.crc,
                entry.compSize,
                entry.size,
                entry.dosTime,
                entry.dosDate,
                copy: (dataOffset, entry.compSize)
            )
        }

        for (name, data) in add {

            let compressed = try deflate(data)

            try emit(
                name,
                8,
                crc32(data),
                UInt64(compressed.count),
                UInt64(data.count),
                0,
                0x5A21,
                data: compressed
            )
        }

        guard count < 65_535,
              offset < 0xF000_0000 else {
            throw ZipError.unsupported(
                "Archive exceeds supported ZIP limits."
            )
        }

        let centralOffset = offset

        try output.write(contentsOf: central)

        var footer = Data()

        footer.put32(0x06054B50)
        footer.put16(0)
        footer.put16(0)
        footer.put16(UInt16(count))
        footer.put16(UInt16(count))
        footer.put32(UInt32(central.count))
        footer.put32(UInt32(centralOffset))
        footer.put16(0)

        try output.write(contentsOf: footer)
    }
}
