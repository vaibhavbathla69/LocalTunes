import Foundation

struct Song: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var relativePath: String
    var originalFilename: String
    var fingerprint: String
    var title: String
    var artist: String
    var album: String
    var genre: String
    var trackNumber: Int
    var duration: Double
    var byteCount: Int64
    var artworkPath: String?
    var addedAt: Date
    var lastPlayedAt: Date?
    var isFavourite: Bool = false
    var discNumber: Int? = nil
    var year: Int? = nil
    var artistTagsVersion: Int? = nil
    var albumArtist: String? = nil

    var effectiveTrackNumber: Int { trackNumber > 0 ? min(65535, trackNumber) : (AlbumPosition.filename(originalFilename).track ?? 0) }
    var effectiveDiscNumber: Int { min(65535, max(1, discNumber ?? AlbumPosition.filename(originalFilename).disc ?? 1)) }

    static func text(_ value: String?, fallback: String) -> String {
        let clean = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return clean.isEmpty ? fallback : clean
    }

    static func fallbackTitle(filename: String) -> String {
        text((filename as NSString).deletingPathExtension, fallback: "Untitled")
    }
}

struct Playlist: Identifiable, Codable, Sendable {
    var id = UUID().uuidString
    var name: String
    var songIDs: [String] = []
    var createdAt = Date()
}

enum RepeatMode: String, Codable, CaseIterable, Sendable {
    case off, all, one
    var symbol: String { self == .one ? "repeat.1" : "repeat" }
    var next: Self { Self.allCases[(Self.allCases.firstIndex(of: self)! + 1) % Self.allCases.count] }
}

struct QueueEntry: Codable, Identifiable, Equatable, Sendable {
    var id = UUID().uuidString
    var songID: String
    var isManual: Bool? = nil
    var played: Bool? = nil
}

struct PlaybackSource: Codable, Equatable, Sendable {
    var title: String
    var kind: String
    var heading: String { kind == "album" ? "Playing next from the album · \(title)" : "Playing next from \(title)" }
}

struct PlaybackPosition: Codable, Sendable {
    var entryID: String?
    var seconds: Double
}

/// Queue identity is independent of song identity: the same song may occur twice.
struct PlaybackQueue: Codable, Equatable, Sendable {
    var entries: [QueueEntry] = []
    var originalOrder: [String] = []
    var currentID: String?
    var shuffle = false
    var repeatMode: RepeatMode = .off
    var position: Double = 0
    // Optional so queues saved by earlier app versions still decode.
    private(set) var playNextEntryIDs: [String]?
    var source: PlaybackSource? = nil
    var currentIndex: Int? { entries.firstIndex { $0.id == currentID } }
    var current: QueueEntry? { currentIndex.map { entries[$0] } }
    var upcoming: [QueueEntry] { currentIndex.map { Array(entries.dropFirst($0 + 1)) } ?? [] }
    var manualEntries: [QueueEntry] { upcoming.filter { isManual($0) && $0.played != true } }
    var sourceEntries: [QueueEntry] { upcoming.filter { !isManual($0) } }

    private func isManual(_ entry: QueueEntry) -> Bool {
        entry.isManual ?? (playNextEntryIDs?.contains(entry.id) == true)
    }

    private mutating func normalizeManualEntries() {
        let legacy = Set(playNextEntryIDs ?? [])
        for index in entries.indices where entries[index].isManual == nil && legacy.contains(entries[index].id) {
            entries[index].isManual = true
        }
    }

    mutating func replace(_ songIDs: [String], startAt index: Int, source: PlaybackSource? = nil, preserveManual: Bool = false) {
        let pending = preserveManual ? manualEntries.map { entry -> QueueEntry in
            var copy = entry; copy.isManual = true; return copy
        } : []
        entries = songIDs.map { QueueEntry(songID: $0) }
        currentID = entries.indices.contains(index) ? entries[index].id : entries.first?.id
        if let currentIndex { entries.insert(contentsOf: pending, at: currentIndex + 1) }
        else if !pending.isEmpty { entries = pending; currentID = pending.first?.id }
        originalOrder = entries.map(\.id)
        self.source = source
        position = 0
        playNextEntryIDs = nil
        if shuffle { randomizeUpcoming() }
    }

    func following(automatic: Bool) -> QueueEntry? {
        guard let index = currentIndex else { return entries.first }
        if automatic && repeatMode == .one { return entries[index] }
        if let next = entries.dropFirst(index + 1).first(where: { !isManual($0) || $0.played != true }) { return next }
        return repeatMode == .all ? entries.first(where: { !isManual($0) }) : nil
    }

    mutating func select(_ entryID: String) {
        normalizeManualEntries()
        guard entryID != currentID, let destination = entries.firstIndex(where: { $0.id == entryID }) else { return }
        if let index = currentIndex {
            let passed = destination > index ? Array(index..<destination) : [index]
            for offset in passed where isManual(entries[offset]) { entries[offset].played = true }
        }
        currentID = entryID
    }

    mutating func jump(to entryID: String) {
        guard let target = entries.first(where: { $0.id == entryID }) else { return }
        if !isManual(target) {
            let pending = manualEntries
            let pendingIDs = Set(pending.map(\.id))
            entries.removeAll { pendingIDs.contains($0.id) }
            if let index = entries.firstIndex(where: { $0.id == entryID }) {
                entries.insert(contentsOf: pending, at: index + 1)
            }
            originalOrder = entries.map(\.id)
        }
        select(entryID)
    }

    @discardableResult
    mutating func append(_ songID: String, next: Bool) -> String {
        normalizeManualEntries()
        let entry = QueueEntry(songID: songID, isManual: true)
        if let index = currentIndex {
            let pending = Set(manualEntries.map(\.id))
            let insertion = (entries.lastIndex { pending.contains($0.id) } ?? index) + 1
            let predecessor = entries[insertion - 1].id
            entries.insert(entry, at: insertion)
            playNextEntryIDs = entries.filter { pending.contains($0.id) }.map(\.id) + [entry.id]
            let originalInsertion = originalOrder.firstIndex(of: predecessor).map { $0 + 1 } ?? originalOrder.count
            originalOrder.insert(entry.id, at: originalInsertion)
        } else {
            entries.append(entry)
            originalOrder.append(entry.id)
        }
        if currentID == nil { currentID = entry.id }
        return entry.id
    }

    mutating func toggleShuffle() {
        shuffle.toggle()
        if shuffle { randomizeUpcoming() }
        else {
            let ranks = Dictionary(uniqueKeysWithValues: originalOrder.enumerated().map { ($0.element, $0.offset) })
            entries.sort { ranks[$0.id, default: Int.max] < ranks[$1.id, default: Int.max] }
            keepPlayNextAhead()
        }
    }

    private mutating func randomizeUpcoming() {
        guard let index = currentIndex else { entries.shuffle(); return }
        let prefix = Array(entries[...index])
        let pending = Set(manualEntries.map(\.id))
        let upcoming = entries.dropFirst(index + 1)
        entries = prefix + upcoming.filter { pending.contains($0.id) } + upcoming.filter { !pending.contains($0.id) }.shuffled()
    }

    private mutating func keepPlayNextAhead() {
        guard let index = currentIndex else { return }
        let pending = Set(manualEntries.map(\.id))
        // Only pending entries still ahead of playback belong to the next batch.
        let upcoming = entries.dropFirst(index + 1)
        entries = Array(entries[...index]) + upcoming.filter { pending.contains($0.id) } + upcoming.filter { !pending.contains($0.id) }
    }

    mutating func remove(entryIDs: Set<String>) {
        let successor = following(automatic: false)?.id
        entries.removeAll { entryIDs.contains($0.id) }
        originalOrder.removeAll { entryIDs.contains($0) }
        playNextEntryIDs?.removeAll { entryIDs.contains($0) }
        if let id = currentID, entryIDs.contains(id) {
            currentID = entries.first(where: { $0.id == successor })?.id ?? entries.first?.id
            position = 0
        }
    }

    mutating func move(from: IndexSet, to: Int) {
        let selected = from.sorted().compactMap { entries.indices.contains($0) ? entries[$0] : nil }
        let insertion = to - from.filter { $0 < to }.count
        for index in from.sorted(by: >) where entries.indices.contains(index) { entries.remove(at: index) }
        entries.insert(contentsOf: selected, at: min(max(0, insertion), entries.count))
        originalOrder = entries.map(\.id)
    }

    mutating func clearManualQueue() { remove(entryIDs: Set(manualEntries.map(\.id))) }

    /// Reorder only this section; the current song and the other section stay put.
    mutating func moveUpcoming(entryIDs: [String], before destinationID: String?, manual: Bool) {
        let section = manual ? manualEntries : sourceEntries
        let selected = Set(entryIDs)
        let moving = section.filter { selected.contains($0.id) }
        guard !moving.isEmpty else { return }
        var reordered = section.filter { !selected.contains($0.id) }
        let insertion = destinationID.flatMap { id in reordered.firstIndex { $0.id == id } } ?? reordered.count
        reordered.insert(contentsOf: moving, at: insertion)
        let sectionIDs = Set(section.map(\.id))
        let indices = entries.indices.filter { sectionIDs.contains(entries[$0].id) }
        for (index, entry) in zip(indices, reordered) { entries[index] = entry }
        originalOrder = entries.map(\.id)
    }
}

enum LibrarySort: String, CaseIterable, Sendable { case title, added, played, albumTrack, mostPlayed }
enum LibraryGroup: String, CaseIterable, Sendable { case album, artist, genre }
struct GroupSummary: Identifiable, Sendable {
    var name: String
    var count: Int
    var key: String? = nil
    var value: String { key ?? name }
    var id: String { value }
}

struct AlbumSummary: Sendable {
    var count: Int
    var duration: Double
    var artist: String
    var hasCustomOrder: Bool
    var maxDisc: Int
}

struct AlbumDestination: Identifiable {
    var name: String
    var key: String? = nil
    var value: String { key ?? name }
    var id: String { value }
}

enum LibraryError: LocalizedError {
    case message(String)
    var errorDescription: String? { switch self { case .message(let text): return text } }
}
