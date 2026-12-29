// Pure Embedded Swift formatting helpers — zero Foundation, zero C stdio.

/// Formats a floating-point number cleanly with a Unicode minus sign and optional decimal places.
public func fmt(_ value: Float, decimals: Int = 2, trimTrailingZeros: Bool = true) -> String {
    if !value.isFinite { return value.isNaN ? "NaN" : (value < 0 ? "−∞" : "∞") }
    let d = max(0, min(decimals, 4))
    var scale = 1
    for _ in 0..<d { scale *= 10 }
    let scaled = Int((Double(value) * Double(scale)).rounded())
    if scaled == 0 {
        if d == 0 || trimTrailingZeros { return "0" }
        var s = "0."
        for _ in 0..<d { s += "0" }
        return s
    }
    let isNeg = scaled < 0
    let mag = isNeg ? -scaled : scaled
    let whole = mag / scale
    let frac = mag % scale
    let prefix = isNeg ? "−" : ""
    if d == 0 { return "\(prefix)\(whole)" }
    if trimTrailingZeros && frac == 0 { return "\(prefix)\(whole)" }
    var fracStr = "\(frac)"
    while fracStr.count < d { fracStr = "0" + fracStr }
    if trimTrailingZeros {
        while fracStr.last == "0" { fracStr.removeLast() }
    }
    return fracStr.isEmpty ? "\(prefix)\(whole)" : "\(prefix)\(whole).\(fracStr)"
}

/// Formats a signed term like "+ 2.5" or "− 1.2" for inline equations.
public func signedTerm(_ value: Float, decimals: Int = 2) -> String {
    if value < -1e-4 { return "− \(fmt(-value, decimals: decimals))" }
    return "+ \(fmt(value, decimals: decimals))"
}

/// Formats a 2D vector as (x, y).
public func fmtVec(_ v: Vec2, decimals: Int = 2) -> String {
    "(\(fmt(v.x, decimals: decimals)), \(fmt(v.y, decimals: decimals)))"
}

/// Formats an n-dimensional vector as [v₁, v₂, ...].
public func fmtVector(_ v: [Float], decimals: Int = 2) -> String {
    var out = "["
    for i in v.indices {
        if i > 0 { out += ", " }
        out += fmt(v[i], decimals: decimals)
    }
    out += "]"
    return out
}

/// Formats a linear equation a·x + b·y = c cleanly.
public func fmtLinearEq2(a: Float, b: Float, c: Float) -> String {
    let left = "\(fmt(a, decimals: 1))x \(b < 0 ? "−" : "+") \(fmt(b < 0 ? -b : b, decimals: 1))y"
    return "\(left) = \(fmt(c, decimals: 1))"
}

/// Returns a subscript digit string for 1-based math indices.
public func mathSubscript(_ n: Int) -> String {
    let digits: [Character] = ["₀", "₁", "₂", "₃", "₄", "₅", "₆", "₇", "₈", "₉"]
    if n == 0 { return "₀" }
    var x = n < 0 ? -n : n
    var chars: [Character] = []
    while x > 0 {
        chars.append(digits[x % 10])
        x /= 10
    }
    var s = n < 0 ? "₋" : ""
    for i in stride(from: chars.count - 1, through: 0, by: -1) {
        s.append(chars[i])
    }
    return s
}
