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
