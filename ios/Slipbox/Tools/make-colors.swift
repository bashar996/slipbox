// Builds Slipbox/Resources/Assets.xcassets/Colors from reference/design/tokens.json (handover section 8).
// Every token becomes a named colour with light and dark values. A few surfaces the tokens file states
// only as CSS variables (the slip, the two page panels, their hairlines) are added below with the
// values from reference/design/colors_and_type.css. The oklch blobs are converted to sRGB here.
//
// Run from the repository root:  swift ios/Slipbox/Tools/make-colors.swift
import Foundation

struct RGBA { var r, g, b, a: Double }

func hex(_ s: String, alpha: Double = 1) -> RGBA {
    let h = s.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
    let v = UInt32(h, radix: 16)!
    return RGBA(r: Double((v >> 16) & 0xff) / 255, g: Double((v >> 8) & 0xff) / 255, b: Double(v & 0xff) / 255, a: alpha)
}

func rgb(_ r: Double, _ g: Double, _ b: Double, alpha: Double) -> RGBA {
    RGBA(r: r / 255, g: g / 255, b: b / 255, a: alpha)
}

/// `oklch(L C h / a)` to gamma-encoded sRGB, clamped to the gamut.
func oklch(_ s: String) -> RGBA {
    let inner = s.replacingOccurrences(of: "oklch(", with: "").replacingOccurrences(of: ")", with: "")
    let parts = inner.split(separator: "/").map { $0.trimmingCharacters(in: .whitespaces) }
    let lch = parts[0].split(separator: " ").map { Double($0)! }
    let alpha = parts.count > 1 ? Double(parts[1])! : 1
    let (L, C, hue) = (lch[0], lch[1], lch[2] * .pi / 180)
    let a = C * cos(hue), b = C * sin(hue)
    let l_ = L + 0.3963377774 * a + 0.2158037573 * b
    let m_ = L - 0.1055613458 * a - 0.0638541728 * b
    let s_ = L - 0.0894841775 * a - 1.2914855480 * b
    let l = l_ * l_ * l_, m = m_ * m_ * m_, s3 = s_ * s_ * s_
    let lin = [
        4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s3,
        -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s3,
        -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s3
    ]
    let enc = lin.map { x -> Double in
        let c = min(max(x, 0), 1)
        return c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1 / 2.4) - 0.055
    }
    return RGBA(r: enc[0], g: enc[1], b: enc[2], a: alpha)
}

func parse(_ s: String) -> RGBA { s.hasPrefix("oklch") ? oklch(s) : hex(s) }

func component(_ c: RGBA) -> [String: Any] {
    let f = { (x: Double) in String(format: "%.3f", x) }
    return ["color-space": "srgb", "components": ["red": f(c.r), "green": f(c.g), "blue": f(c.b), "alpha": f(c.a)]]
}

func colorset(light: RGBA, dark: RGBA) -> [String: Any] {
    [
        "colors": [
            ["idiom": "universal", "color": component(light)],
            ["idiom": "universal", "appearances": [["appearance": "luminosity", "value": "dark"]], "color": component(dark)]
        ],
        "info": ["author": "xcode", "version": 1]
    ]
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let tokensURL = root.appendingPathComponent("reference/design/tokens.json")
let out = root.appendingPathComponent("ios/Slipbox/Slipbox/Resources/Assets.xcassets/Colors")

let json = try JSONSerialization.jsonObject(with: Data(contentsOf: tokensURL)) as! [String: Any]
let tokens = (json["color"] as! [String: Any])["tokens"] as! [[String: Any]]

var sets: [(String, RGBA, RGBA)] = tokens.map { t in
    let v = t["value"] as! [String: String]
    return (t["name"] as! String, parse(v["light"]!), parse(v["dark"]!))
}

// Surfaces from colors_and_type.css that tokens.json does not list as named colours.
sets += [
    ("slip", hex("#F7EDC4", alpha: 0.85), hex("#4E4424", alpha: 0.85)),               // --slip-rgb at 85%
    ("page-b", rgb(253, 251, 247, alpha: 0.86), rgb(33, 31, 28, alpha: 0.86)),       // .sb-panel-main: paper-rgb at 86%
    ("page-a", rgb(247, 243, 235, alpha: 0.55), rgb(30, 28, 25, alpha: 0.55)),       // .sb-panel-side: paper-rgb-2 at 55%
    ("hairline-b", rgb(255, 255, 255, alpha: 0.78), rgb(46, 43, 39, alpha: 0.78)),   // --glass at 78%
    ("hairline-a", rgb(255, 255, 255, alpha: 0.62), rgb(46, 43, 39, alpha: 0.62))    // --glass at 62%
]

// Lamplight (Dec 19 dark theme, canvas "Dark theme · two directions", A boards). Dark mode is a warm
// near-black with one accent; no yellow, olive, gold or blue surfaces, no glow behind the pages.
// The link types are the one exception: a line and its label keep their own colour in the graph.
// Light mode keeps today's paper. Contrast on the panel #1C1A17: text 4.5:1 or more, edges 3:1 or more.
func setDark(_ name: String, _ dark: RGBA) {
    guard let i = sets.firstIndex(where: { $0.0 == name }) else { fatalError("no token \(name)") }
    sets[i].2 = dark
}
for (name, value) in [
    ("bg", "#141210"),                                   // window
    ("paper", "#1C1A17"), ("paper-2", "#1C1A17"),        // panels
    ("surface", "#2A2622"),                              // field and card fill: raised, so it shows on the panel
    ("card", "#24201C"), ("slip", "#24201C"),            // raised cards: quote, candidates, selected note
    ("rule", "#3A352E"), ("rule-2", "#6E675B"),          // card hairline; dashed drop zones (3:1)
    ("ink", "#EEE8DC"), ("ink-1", "#E8E2D6"), ("ink-2", "#E0D9CC"), ("ink-3", "#D7D0C3"),
    ("ink-4", "#B9B1A3"), ("muted", "#B9B1A3"),          // secondary text, 8.2:1
    ("faint", "#9A9284"),                                // placeholders and Markdown markers, 5.2:1
    ("accent", "#E8795C"), ("accent-ink", "#E8795C"),    // the only accent, 6.1:1
    ("hl", "#3A2A22"),                                   // ==highlight==: a warm tint, not yellow
    ("gold", "#D7D0C3"), ("blue", "#B9B1A3"), ("blue-bg", "#2A2622")  // no gold or blue in dark
] { setDark(name, hex(value)) }
setDark("page-a", hex("#1C1A17")); setDark("page-b", hex("#1C1A17"))
setDark("hairline-a", hex("#EEE8DC", alpha: 0.07)); setDark("hairline-b", hex("#EEE8DC", alpha: 0.07))
// The window is plain paper in both modes: the blobs tinted the rail's glass.
let dropped: Set = ["blob-1", "blob-2", "blob-3"]
sets.removeAll { dropped.contains($0.0) }
sets += [
    ("edge", hex("#8F897E"), hex("#7A7265")),            // field and control edges, 3:1 on the panel and on a field
    ("on-accent", hex("#FFFFFF"), hex("#1A1310")),       // text on an accent fill, 6.4:1 in dark
    ("off-fill", hex("#E9E3D7"), hex("#2A2622")),        // disabled primary button
    ("off-label", hex("#5E5A52"), hex("#A79F91")),       // its label: 5.7:1 dark, 5.9:1 light
    ("graph-seq", hex("#5E5A52"), hex("#8C8477")),       // sequence lines in the graph
    ("sel-fill", hex("#1F1D1A"), hex("#2E2925")),        // a selected chip, segment or format button
    ("sel-label", hex("#F3EFE6"), hex("#EEE8DC")),       // its label
    ("sel-row", hex("#F6DED5"), hex("#3B2B24")),         // the row you are on; the accent on it is 4.6:1 or more
    ("link-supports", hex("#39724A"), hex("#8FC29B")),   // link types: 4.9:1 or more as text on both pages
    ("link-extends", hex("#2F5F95"), hex("#8DB4E0")),
    ("link-example", hex("#85477A"), hex("#D9A3CF"))
]

let fm = FileManager.default
try? fm.removeItem(at: out)
try fm.createDirectory(at: out, withIntermediateDirectories: true)
let folderInfo: [String: Any] = ["info": ["author": "xcode", "version": 1]]
try JSONSerialization.data(withJSONObject: folderInfo, options: [.prettyPrinted, .sortedKeys])
    .write(to: out.appendingPathComponent("Contents.json"))

for (name, light, dark) in sets {
    let dir = out.appendingPathComponent("\(name).colorset")
    try fm.createDirectory(at: dir, withIntermediateDirectories: true)
    let data = try JSONSerialization.data(withJSONObject: colorset(light: light, dark: dark), options: [.prettyPrinted, .sortedKeys])
    try data.write(to: dir.appendingPathComponent("Contents.json"))
}
print("Wrote \(sets.count) colours to \(out.path)")
