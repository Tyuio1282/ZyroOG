
import Foundation

struct CatalogEntry: Identifiable, Hashable {
    let version: String
    let season: String
    let gid: String
    let note: String

    var id: String { version }

    var driveURL: URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "drive.google.com"
        components.path = "/uc"
        components.queryItems = [
            URLQueryItem(name: "export", value: "download"),
            URLQueryItem(name: "id", value: gid)
        ]

        return components.url!
    }
}

enum Catalog {
    static let all: [CatalogEntry] = [
        .init(version: "13.40.1", season: "Ch2S3", gid: "1kYW-PZ4XPeoCBXO5BVjvth9A-kNPpz4-", note: "★ newest iOS build under Ch3 · last App Store build"),
        .init(version: "13.40", season: "Ch2S3", gid: "1gnZr2AHpAPwNQasG8CKUSyET4zS7L8TI", note: "same season, 13.40 release"),
        .init(version: "13.30", season: "Ch2S3", gid: "1MaJMiYNcBcyQFmFo6rgQCawfxYwv-HyH", note: "Ch2 S3"),
        .init(version: "13.00", season: "Ch2S3", gid: "1j6QWNY8jo8NuubVu9Vt63yd6JPAprqcD", note: "Season 3 launch build"),
        .init(version: "12.61", season: "Ch2S2", gid: "1O8xjRv4fkzkQUd3cb4AuIr3OqUiBUONf", note: "EZFN hosts this exact build"),
        .init(version: "12.50", season: "Ch2S2", gid: "1h0UhqwwQSnT7TyxG2mr1AGoinYpedRrb", note: "Ch2 S2"),
        .init(version: "12.41", season: "Ch2S2", gid: "1d1ku3HjerxDuUzcFl_MWwqy1O0Gha1t5", note: "Ch2 S2"),
        .init(version: "12.40", season: "Ch2S2", gid: "1-3g9qwD67OZ9ZZEA1nTGNKeMaLG1S2hd", note: "Ch2 S2"),
        .init(version: "12.30", season: "Ch2S2", gid: "1uF6K78NNgsSyFRkAyH33Ce9AudFeqz-t", note: "Ch2 S2"),
        .init(version: "12.20", season: "Ch2S2", gid: "1X4JKfk-Vltp4HTeinatbnZnIzykfuNv_", note: "Ch2 S2"),
        .init(version: "12.00", season: "Ch2S2", gid: "1t_k9i8ADLbPCgbnZGxWWukzJd-XAmLqK", note: "Ch2 S2 launch"),
        .init(version: "11.50.1", season: "Ch2S1", gid: "1OFMI7X1TmhdcSnsCaaOYp2EssYkXd7gB", note: "Ch2 S1 — most stable classic"),
        .init(version: "11.00", season: "Ch2S1", gid: "1JQ9eur6jZzNoDdjIjs91M3tzz2CW0lvq", note: "Chapter 2 launch")
    ]
}
