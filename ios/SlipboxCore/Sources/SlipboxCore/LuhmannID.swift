// Luhmann IDs (handover section 4): alternating number and letter segments, 1, 1a, 1a1, 1a1a.
// An ID never changes once given, and deleted notes keep theirs reserved.
// Reference: segs, cmpId, parentOf, lineage, isValidId, nextChild in logic/slipbox-core.js.

import Foundation

/// The segments of an ID: runs of ASCII digits and runs of a–z. "2a10b" → ["2", "a", "10", "b"].
public func segs(_ id: String) -> [String] {
    var out: [String] = [], cur = "", curIsNum: Bool? = nil
    for ch in id.unicodeScalars {
        let isNum = ("0"..."9").contains(ch), isLetter = ("a"..."z").contains(ch)
        guard isNum || isLetter else { if !cur.isEmpty { out.append(cur); cur = "" }; curIsNum = nil; continue }
        if curIsNum != nil && curIsNum != isNum { out.append(cur); cur = "" }
        cur.unicodeScalars.append(ch); curIsNum = isNum
    }
    if !cur.isEmpty { out.append(cur) }
    return out
}

private func isNumeric(_ seg: String) -> Bool { seg.unicodeScalars.first.map { ("0"..."9").contains($0) } ?? false }

/// A letter segment as a base-26 number: a = 1, z = 26, aa = 27.
func letterValue(_ s: String) -> Int { s.unicodeScalars.reduce(0) { $0 * 26 + Int($1.value) - 96 } }

/// The inverse of letterValue: 1 → a, 27 → aa.
func letters(_ v: Int) -> String {
    var v = v, s = ""
    while v > 0 { let r = (v - 1) % 26; s = String(UnicodeScalar(UInt8(97 + r))) + s; v = (v - 1) / 26 }
    return s
}

/// Compares two numeric segments without overflowing on very long digit runs.
private func compareDigits(_ a: String, _ b: String) -> Int {
    let x = a.drop { $0 == "0" }, y = b.drop { $0 == "0" }
    if x.count != y.count { return x.count < y.count ? -1 : 1 }
    return x == y ? 0 : (x < y ? -1 : 1)
}

/// Sort order: segment by segment, numbers numerically, letters as base 26, a shorter ID before its descendants.
/// Negative when a sorts first, zero when equal, positive otherwise.
public func cmpId(_ a: String, _ b: String) -> Int {
    let A = segs(a), B = segs(b)
    for i in 0..<max(A.count, B.count) {
        if i >= A.count { return -1 }
        if i >= B.count { return 1 }
        if A[i] == B[i] { continue }
        let na = isNumeric(A[i]), nb = isNumeric(B[i])
        if na && nb { return compareDigits(A[i], B[i]) }
        if !na && !nb { let d = letterValue(A[i]) - letterValue(B[i]); return d == 0 ? 0 : (d < 0 ? -1 : 1) }
        return na ? -1 : 1
    }
    return 0
}

/// The ID without its last segment. The parent of a top-level ID is the empty root "".
public func parentOf(_ id: String) -> String { segs(id).dropLast().joined() }

/// The ID followed by each of its ancestors, nearest first: 2a1 → [2a1, 2a, 2].
public func lineage(_ id: String) -> [String] {
    var out = [id], p = parentOf(id)
    while !p.isEmpty { out.append(p); p = parentOf(p) }
    return out
}

private let validIdRegex = try! NSRegularExpression(pattern: "^\\d+([a-z]+\\d+)*[a-z]*$")

/// Valid IDs match `^\d+([a-z]+\d+)*[a-z]*$` (ASCII digits and lowercase letters only).
public func isValidId(_ id: String) -> Bool {
    guard !id.isEmpty, id.unicodeScalars.allSatisfy({ $0.isASCII }) else { return false }
    return validIdRegex.firstMatch(in: id, range: NSRange(location: 0, length: (id as NSString).length)) != nil
}

/// The ID a new note gets when filed behind `parent` ("" for a new line of thought).
/// After a number comes a letter (a…z, aa…); after a letter, or at the root, a number.
/// `all` must include deleted notes, so an ID is never reused.
public func nextChild(_ parent: String, _ all: [Note]) -> String {
    let s = segs(parent)
    let numeric = s.isEmpty || !isNumeric(s[s.count - 1])
    var maxV = 0
    for n in all where n.id != parent && parentOf(n.id) == parent {
        guard let last = segs(n.id).last else { continue }
        let v = numeric ? (Int(last) ?? 0) : letterValue(last)
        if v > maxV { maxV = v }
    }
    return parent + (numeric ? String(maxV + 1) : letters(maxV + 1))
}

/// Sorts IDs in Luhmann order.
public func sortedIds<S: Sequence>(_ ids: S) -> [String] where S.Element == String { ids.sorted { cmpId($0, $1) < 0 } }
