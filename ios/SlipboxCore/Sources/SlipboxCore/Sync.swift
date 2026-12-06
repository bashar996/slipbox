// Sync rules, shared with the desktop app (desktop/src/sync/model.js). Pure functions, no Firebase here.
//
// Cloud layout (the same as the desktop app's): users/{uid}/{collection}/{docId}, one document per item, the
// document holding the item's JSON exactly as a backup does. So the phone and the computers read each other's
// writes unchanged. On a conflict over the same item: notes keep the newer `edited`; other items, the latest write.

import Foundation

public enum SyncCollection: String, CaseIterable, Sendable { case notes, fleeting, sources, lit, index, projects }

/// One item of a box, in any collection.
public enum SyncItem: Equatable, Sendable {
    case note(Note), fleeting(Fleeting), source(Source), lit(LitNote), index(IndexEntry), project(Project)

    public var collection: SyncCollection {
        switch self { case .note: .notes; case .fleeting: .fleeting; case .source: .sources; case .lit: .lit; case .index: .index; case .project: .projects }
    }
    /// The Firestore document ID. Index terms are encoded like JavaScript's encodeURIComponent, so both apps agree.
    public var docId: String {
        switch self {
        case .note(let n): n.id
        case .fleeting(let f): f.id
        case .source(let s): s.id
        case .lit(let l): l.id
        case .project(let p): p.id
        case .index(let e): encodeURIComponentJS(e.term)
        }
    }
    /// The document's data: the item's JSON as a dictionary, ready for Firestore's setData.
    public func json() -> [String: Any] {
        let e = JSONEncoder()
        let data: Data
        switch self {
        case .note(let x): data = try! e.encode(x)
        case .fleeting(let x): data = try! e.encode(x)
        case .source(let x): data = try! e.encode(x)
        case .lit(let x): data = try! e.encode(x)
        case .index(let x): data = try! e.encode(x)
        case .project(let x): data = try! e.encode(x)
        }
        return try! JSONSerialization.jsonObject(with: data) as! [String: Any]
    }
    /// Reads a document written by either app, filling gaps the way an import does (migrate). Nil if unusable.
    public init?(collection: SyncCollection, json: [String: Any], now: Millis) {
        let box = migrate([collection.rawValue: [json]], now: now)
        switch collection {
        case .notes: guard let x = box.notes.first else { return nil }; self = .note(x)
        case .fleeting: guard let x = box.fleeting.first else { return nil }; self = .fleeting(x)
        case .sources: guard let x = box.sources.first else { return nil }; self = .source(x)
        case .lit: guard let x = box.lit.first else { return nil }; self = .lit(x)
        case .index: guard let x = box.index.first else { return nil }; self = .index(x)
        case .projects: guard let x = box.projects.first else { return nil }; self = .project(x)
        }
    }
}

/// A box as collection → document ID → item: the shape both sides of a sync compare.
public typealias SyncMaps = [SyncCollection: [String: SyncItem]]

public enum SyncChange: Equatable, Sendable {
    case set(SyncItem)
    case delete(SyncCollection, id: String)
    public var collection: SyncCollection { switch self { case .set(let i): i.collection; case .delete(let c, _): c } }
    public var docId: String { switch self { case .set(let i): i.docId; case .delete(_, let id): id } }
}

extension Box {
    /// Every item, by collection, in the box's own order.
    public var syncItems: [SyncCollection: [SyncItem]] {
        [.notes: notes.map(SyncItem.note), .fleeting: fleeting.map(SyncItem.fleeting), .sources: sources.map(SyncItem.source),
         .lit: lit.map(SyncItem.lit), .index: index.map(SyncItem.index), .projects: projects.map(SyncItem.project)]
    }
    public var syncMaps: SyncMaps {
        syncItems.mapValues { Dictionary($0.map { ($0.docId, $0) }, uniquingKeysWith: { a, _ in a }) }
    }
    var isEmptyBox: Bool { notes.isEmpty && fleeting.isEmpty && sources.isEmpty && lit.isEmpty && index.isEmpty && projects.isEmpty }
}

/// The writes that bring the cloud (as last seen, `shadow`) up to `box`.
public func syncDiff(shadow: SyncMaps, box: Box) -> [SyncChange] {
    let now = box.syncMaps
    var ops: [SyncChange] = []
    for col in SyncCollection.allCases {
        let before = shadow[col] ?? [:], after = now[col] ?? [:]
        for item in box.syncItems[col] ?? [] where before[item.docId] != item && after[item.docId] == item { ops.append(.set(item)) }
        for id in before.keys.sorted() where after[id] == nil { ops.append(.delete(col, id: id)) }
    }
    return ops
}

/// Rebuilds a box from maps, keeping `order`'s order for existing items, appending new ones, and sorting where order
/// has meaning (inbox newest first, index by term, literature notes by number), as the desktop app does.
func rebuild(_ maps: SyncMaps, order: Box) -> Box {
    func arrange(_ col: SyncCollection, _ old: [SyncItem]) -> [SyncItem] {
        let map = maps[col] ?? [:]
        var seen = Set<String>(), out: [SyncItem] = []
        for it in old where map[it.docId] != nil && !seen.contains(it.docId) { out.append(map[it.docId]!); seen.insert(it.docId) }
        for id in map.keys.sorted() where !seen.contains(id) { out.append(map[id]!) }
        return out
    }
    var b = Box()
    let o = order.syncItems
    for col in SyncCollection.allCases {
        for it in arrange(col, o[col] ?? []) {
            switch it {
            case .note(let x): b.notes.append(x)
            case .fleeting(let x): b.fleeting.append(x)
            case .source(let x): b.sources.append(x)
            case .lit(let x): b.lit.append(x)
            case .index(let x): b.index.append(x)
            case .project(let x): b.projects.append(x)
            }
        }
    }
    b.fleeting = b.fleeting.enumerated().sorted { ($1.element.ts, $0.offset) < ($0.element.ts, $1.offset) }.map(\.element)
    b.index = b.index.enumerated().sorted { a, c in let r = a.element.term.localizedCompare(c.element.term); return r == .orderedSame ? a.offset < c.offset : r == .orderedAscending }.map(\.element)
    let num = { (l: LitNote) in Int(l.id.filter { $0.isASCII && $0.isNumber }) ?? 0 }
    b.lit = b.lit.enumerated().sorted { (num($0.element), $0.offset) < (num($1.element), $1.offset) }.map(\.element)
    return b
}

/// Applies changes made elsewhere. A note only takes a remote version that isn't older than the local one,
/// so an offline edit isn't lost to a stale echo. Returns nil when nothing changed.
public func applyRemote(_ box: Box, _ changes: [SyncChange]) -> Box? {
    var maps = box.syncMaps, changed = false
    for c in changes {
        switch c {
        case .delete(let col, let id):
            if maps[col]?[id] != nil { maps[col]![id] = nil; changed = true }
        case .set(let item):
            let local = maps[item.collection]?[item.docId]
            if local == item { continue }
            if case .note(let l)? = local, case .note(let r) = item, l.edited > r.edited { continue }
            maps[item.collection, default: [:]][item.docId] = item; changed = true
        }
    }
    return changed ? rebuild(maps, order: box) : nil
}

/// Renames a note everywhere it's referenced: links, inline [[id]] links, index entries and project outlines.
func renameNote(_ box: Box, from: String, to: String) -> Box {
    var b = box
    let re = try! NSRegularExpression(pattern: "\\[\\[([0-9a-z]+)\\]\\]")
    func swap(_ body: String) -> String {
        let ns = body as NSString
        var out = "", cursor = 0
        for m in re.matches(in: body, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: cursor, length: m.range.location - cursor))
            out += ns.substring(with: m.range(at: 1)) == from ? "[[\(to)]]" : ns.substring(with: m.range)
            cursor = m.range.location + m.range.length
        }
        return out + ns.substring(from: cursor)
    }
    for i in b.notes.indices {
        if b.notes[i].id == from { b.notes[i].id = to }
        b.notes[i].body = swap(b.notes[i].body)
        for j in b.notes[i].links.indices where b.notes[i].links[j].to == from { b.notes[i].links[j].to = to }
    }
    for i in b.index.indices { b.index[i].ids = b.index[i].ids.map { $0 == from ? to : $0 } }
    for i in b.projects.indices { b.projects[i].items = b.projects[i].items.map { $0 == .note(id: from) ? .note(id: to) : $0 } }
    return b
}

/// The first sign-in on a device that already has notes: combine its box with the cloud's.
/// One side empty: take the other. The same item on both: notes keep the newer `edited`, other items the cloud's.
/// Two *different* notes with the same ID (both filed behind 2a while offline): the local one moves to the next
/// free ID, so neither is lost. Returns the box and the renames as (from, to).
public func mergeFirstSync(local: Box, cloud: Box) -> (box: Box, renamed: [(String, String)]) {
    if local.isEmptyBox { return (cloud, []) }
    if cloud.isEmptyBox { return (local, []) }
    var mine = local, renamed: [(String, String)] = []
    let cloudNotes = Dictionary(cloud.notes.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    for n in local.notes {
        if let c = cloudNotes[n.id], c.created != n.created {
            let to = nextChild(parentOf(n.id), cloud.notes + mine.notes)
            mine = renameNote(mine, from: n.id, to: to)
            renamed.append((n.id, to))
        }
    }
    let lm = mine.syncMaps, cm = cloud.syncMaps
    var merged: SyncMaps = [:]
    for col in SyncCollection.allCases {
        var m = (lm[col] ?? [:]).merging(cm[col] ?? [:]) { _, cloudItem in cloudItem }
        if col == .notes {
            for (id, l) in lm[.notes] ?? [:] {
                if case .note(let ln) = l, case .note(let cn)? = cm[.notes]?[id], ln.edited > cn.edited { m[id] = l }
            }
        }
        merged[col] = m
    }
    var order = cloud
    order.notes += mine.notes; order.fleeting += mine.fleeting; order.sources += mine.sources
    order.lit += mine.lit; order.index += mine.index; order.projects += mine.projects
    return (rebuild(merged, order: order), renamed)
}

/// The same clash arriving live: if a remote note has a local note's ID but is a different note (different
/// `created`), the local one moves aside before the remote one is applied.
public func resolveIdClash(_ box: Box, _ changes: [SyncChange]) -> (box: Box, renamed: [(String, String)]) {
    var out = box, renamed: [(String, String)] = []
    for c in changes {
        guard case .set(.note(let remote)) = c, let local = out.notes.first(where: { $0.id == remote.id }), local.created != remote.created else { continue }
        let to = nextChild(parentOf(remote.id), out.notes + [remote])
        out = renameNote(out, from: remote.id, to: to)
        renamed.append((remote.id, to))
    }
    return (out, renamed)
}

/// JavaScript's encodeURIComponent: everything but A–Z a–z 0–9 - _ . ! ~ * ' ( ) is percent-encoded (UTF-8).
public func encodeURIComponentJS(_ s: String) -> String {
    var allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")
    return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
}

extension Box {
    /// A box from cloud documents (any order). Used to read a whole account and to store the last-agreed state
    /// ("shadow") on the device as an ordinary Codable box.
    public init(syncItems items: [SyncItem]) {
        var maps: SyncMaps = [:]
        for it in items { maps[it.collection, default: [:]][it.docId] = it }
        self = rebuild(maps, order: Box())
    }
}
