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
        case .corrupt(let s): return "Bad IPA: \(s)"
        case .unsupported(let s): return "Unsupported: \(s)"
        }
    }
}

func le16(_ b: [UInt8], _ o: Int) -> UInt16 { UInt16(b[o]) | (UInt16(b[o + 1]) << 8) }
func le32(_ b: [UInt8], _ o: Int) -> UInt32 {
    UInt32(b[o]) | (UInt32(b[o + 1]) << 8) | (UInt32(b[o + 2]) << 16) | (UInt32(b[o + 3]) << 24)
}

extension Data {
    mutating func put16(_ v: UInt16) { append(UInt8(v & 0xff)); append(UInt8(v >> 8)) }
    mutating func put32(_ v: UInt32) {
        append(UInt8(v & 0xff)); append(UInt8((v >> 8) & 0xff))
        append(UInt8((v >> 16) & 0xff)); append(UInt8((v >> 24) & 0xff))
    }
}

enum MiniZip {

    static func list(_ url: URL) throws -> [ZipEntry] {
        let h = try FileHandle(forReadingFrom: url)
        defer { try? h.close() }
        let total = try h.seekToEnd()
        guard total > 22 else { throw ZipError.corrupt("too small") }
        let tailLen = Int(min(total, 70_000))
        try h.seek(toFileOffset: total - UInt64(tailLen))
        let tail = [UInt8](try h.read(upToCount: tailLen) ?? Data())
        var e = tail.count - 22
        while e >= 0 {
            if tail[e] == 0x50, tail[e + 1] == 0x4b, tail[e + 2] == 0x05, tail[e + 3] == 0x06 { break }
            e -= 1
        }
        guard e >= 0 else { throw ZipError.corrupt("no end-of-central-directory") }
        let count = Int(le16(tail, e + 10))
        let cdSize = Int(le32(tail, e + 12))
        let cdOff = UInt64(le32(tail, e + 16))
        guard cdOff != 0xFFFF_FFFF, cdSize != 0xFFFF_FFFF else { throw ZipError.unsupported("zip64") }
        try h.seek(toFileOffset: cdOff)
        let cd = [UInt8](try h.read(upToCount: cdSize) ?? Data())
        var p = 0
        var out: [ZipEntry] = []
        out.reserveCapacity(count)
        while p + 46 <= cd.count, le32(cd, p) == 0x0201_4b50 {
            let method = le16(cd, p + 10)
            let t = le16(cd, p + 12), d = le16(cd, p + 14)
            let crc = le32(cd, p + 16)
            let cs = le32(cd, p + 20), us = le32(cd, p + 24)
            let nl = Int(le16(cd, p + 28)), el = Int(le16(cd, p + 30)), cl = Int(le16(cd, p + 32))
            let lo = UInt64(le32(cd, p + 42))
            let name = String(decoding: cd[(p + 46)..<(p + 46 + nl)], as: UTF8.self)
            out.append(ZipEntry(path: name, method: method, crc: crc, compSize: UInt64(cs),
                                size: UInt64(us), localOffset: lo, dosTime: t, dosDate: d))
            p += 46 + nl + el + cl
        }
        return out
    }

    static func readData(_ url: URL, entry: ZipEntry, cap: Int = 32 << 20) throws -> Data {
        let h = try FileHandle(forReadingFrom: url)
        defer { try? h.close() }
        try h.seek(toFileOffset: entry.localOffset)
        let lh = [UInt8](try h.read(upToCount: 30) ?? Data())
        guard lh.count == 30, le32(lh, 0) == 0x0403_4b50 else { throw ZipError.corrupt("local header \(entry.path)") }
        let dataOff = entry.localOffset + 30 + UInt64(le16(lh, 26)) + UInt64(le16(lh, 28))
        guard entry.compSize <= UInt64(cap), entry.size <= UInt64(cap) else { throw ZipError.unsupported("entry too big: \(entry.path)") }
        try h.seek(toFileOffset: dataOff)
        let raw = try h.read(upToCount: Int(entry.compSize)) ?? Data()
        if entry.method == 0 { return raw }
        if entry.method == 8 { return try inflate(raw, expected: Int(entry.size)) }
        throw ZipError.unsupported("compression method \(entry.method)")
    }

    static func inflate(_ src: Data, expected: Int) throws -> Data {
        if expected == 0 { return Data() }
        var out = Data(count: expected)
        let n = src.withUnsafeBytes { (sp: UnsafeRawBufferPointer) -> Int in
            out.withUnsafeMutableBytes { (dp: UnsafeMutableRawBufferPointer) -> Int in
                compression_decode_buffer(dp.bindMemory(to: UInt8.self).baseAddress!, expected,
                                           sp.bindMemory(to: UInt8.self).baseAddress!, src.count,
                                           nil, COMPRESSION_ZLIB)
            }
        }
        guard n == expected else { throw ZipError.corrupt("inflate \(n)/\(expected)") }
        return out
    }

    static func deflate(_ src: Data) throws -> Data {
        if src.isEmpty { return Data() }
        let cap = src.count + 65_536 + src.count / 1024
        var out = Data(count: cap)
        let n = src.withUnsafeBytes { (sp: UnsafeRawBufferPointer) -> Int in
            out.withUnsafeMutableBytes { (dp: UnsafeMutableRawBufferPointer) -> Int in
                compression_encode_buffer(dp.bindMemory(to: UInt8.self).baseAddress!, cap,
                                           sp.bindMemory(to: UInt8.self).baseAddress!, src.count,
                                           nil, COMPRESSION_ZLIB)
            }
        }
        guard n > 0 else { throw ZipError.unsupported("deflate failed") }
        out.count = n
        return out
    }

    static let crcTable: [UInt32] = (0..<256).map { i -> UInt32 in
        var c = UInt32(i)
        for _ in 0..<8 { c = (c & 1) != 0 ? 0xEDB8_8320 ^ (c >> 1) : c >> 1 }
        return c
    }

    static func crc32(_ data: Data) -> UInt32 {
        var c: UInt32 = 0xFFFF_FFFF
        for b in data { c = crcTable[Int((c ^ UInt32(b)) & 0xFF)] ^ (c >> 8) }
        return c ^ 0xFFFF_FFFF
    }

    static func repack(from src: URL, to dst: URL, modify: [String: Data], add: [String: Data]) throws {
        let entries = try list(src)
        let fm = FileManager.default
        try? fm.removeItem(at: dst)
        fm.createFile(atPath: dst.path, contents: nil)
        let out = try FileHandle(forWritingTo: dst)
        defer { try? out.close() }
        let inp = try FileHandle(forReadingFrom: src)
        defer { try? inp.close() }

        var offset: UInt64 = 0
        var central = Data()
        var count = 0

        func emit(_ name: String, _ method: UInt16, _ crc: UInt32, _ comp: UInt64, _ size: UInt64,
                  _ t: UInt16, _ d: UInt16, data: Data? = nil, copy: (UInt64, UInt64)? = nil) throws {
            let nb = Array(name.utf8)
            var lh = Data()
            lh.put32(0x0403_4b50); lh.put16(20); lh.put16(0x0800); lh.put16(method)
            lh.put16(t); lh.put16(d); lh.put32(crc); lh.put32(UInt32(comp)); lh.put32(UInt32(size))
            lh.put16(UInt16(nb.count)); lh.put16(0)
            lh.append(contentsOf: nb)
            let localOff = offset
            try out.write(contentsOf: lh)
            offset += UInt64(lh.count)
            if let x = data {
                try out.write(contentsOf: x)
                offset += UInt64(x.count)
            } else if let c = copy, c.1 > 0 {
                try inp.seek(toFileOffset: c.0)
                var left = c.1
                while left > 0 {
                    let chunk = try inp.read(upToCount: Int(min(left, 1 << 20))) ?? Data()
                    if chunk.isEmpty { break }
                    try out.write(contentsOf: chunk)
                    left -= UInt64(chunk.count)
                }
                guard left == 0 else { throw ZipError.corrupt("short copy \(name)") }
                offset += c.1
            }
            var cr = Data()
            cr.put32(0x0201_4b50); cr.put16(20); cr.put16(20); cr.put16(0x0800); cr.put16(method)
            cr.put16(t); cr.put16(d); cr.put32(crc); cr.put32(UInt32(comp)); cr.put32(UInt32(size))
            cr.put16(UInt16(nb.count)); cr.put16(0); cr.put16(0); cr.put16(0); cr.put16(0)
            cr.put32(0); cr.put32(UInt32(localOff))
            cr.append(contentsOf: nb)
            central.append(cr)
            count += 1
        }

        for e in entries {
            if let repl = modify[e.path] {
                let z = try deflate(repl)
                try emit(e.path, z.isEmpty ? 0 : 8, crc32(repl), UInt64(z.count), UInt64(repl.count),
                         e.dosTime, e.dosDate, data: z)
                continue
            }
            try inp.seek(toFileOffset: e.localOffset)
            let lh = [UInt8](try inp.read(upToCount: 30) ?? Data())
            guard lh.count == 30 else { throw ZipError.corrupt("eof at \(e.path)") }
            let n = Int(le16(lh, 26)), x = Int(le16(lh, 28))
            let dataOff = e.localOffset + 30 + UInt64(n) + UInt64(x)
            try emit(e.path, e.method, e.crc, e.compSize, e.size, e.dosTime, e.dosDate,
                     copy: (dataOff, e.compSize))
        }

        for (name, d) in add {
            let z = try deflate(d)
            try emit(name, z.isEmpty ? 0 : 8, crc32(d), UInt64(z.count), UInt64(d.count),
                     0, 0x5A21, data: z)
        }

        guard offset < 0xF000_0000, count < 65_535 else { throw ZipError.unsupported("IPA too big (>4 GB)") }
        let cdOff = offset
        try out.write(contentsOf: central)
        var eo = Data()
        eo.put32(0x0605_4b50); eo.put16(0); eo.put16(0); eo.put16(UInt16(count)); eo.put16(UInt16(count))
        eo.put32(UInt32(central.count)); eo.put32(UInt32(cdOff)); eo.put16(0)
        try out.write(contentsOf: eo)
    }
}
