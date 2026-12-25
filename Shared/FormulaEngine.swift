import Foundation

/// Evaluates basic spreadsheet formulas (`=SUM(...)`, `=AVG(...)`, `=COUNT(...)`) over a 2D table of strings.
enum FormulaEngine {
    enum FunctionName: String {
        case sum = "SUM"
        case avg = "AVG"
        case average = "AVERAGE"
        case count = "COUNT"
    }

    private struct CellIndex: Hashable {
        let row: Int
        let col: Int
    }

    private static let cellRefRegex: NSRegularExpression = {
        // Matches e.g. A1, B12, AA3
        try! NSRegularExpression(pattern: "^([A-Za-z]+)([1-9][0-9]*)$")
    }()

    private static let formulaRegex: NSRegularExpression = {
        // Matches e.g. =SUM(A1:A5) or =AVG(B2, B3)
        try! NSRegularExpression(pattern: "^=\\s*([A-Za-z]+)\\s*\\((.*)\\)\\s*$")
    }()

    private static let numberFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 4
        return formatter
    }()

    /// Returns `true` when the raw cell string is a formula (starts with `=`).
    static func isFormula(_ raw: String) -> Bool {
        raw.trimmingCharacters(in: .whitespaces).hasPrefix("=")
    }

    /// Evaluates every cell in `rows`, resolving `=SUM(...)`, `=AVG(...)`, and `=COUNT(...)` formulas.
    static func evaluateAll(rows: [[String]]) -> [[String]] {
        var cache: [CellIndex: String] = [:]
        var visiting: Set<CellIndex> = []

        return rows.indices.map { r in
            rows[r].indices.map { c in
                evaluateCell(at: CellIndex(row: r, col: c), in: rows, cache: &cache, visiting: &visiting)
            }
        }
    }

    /// Evaluates a single cell at `(row, col)` within `rows`.
    static func evaluateCell(row: Int, col: Int, in rows: [[String]]) -> String {
        var cache: [CellIndex: String] = [:]
        var visiting: Set<CellIndex> = []
        return evaluateCell(at: CellIndex(row: row, col: col), in: rows, cache: &cache, visiting: &visiting)
    }

    /// Converts a 0-based column index to spreadsheet column letters (`0 -> A`, `25 -> Z`, `26 -> AA`).
    static func columnLabel(for index: Int) -> String {
        guard index >= 0 else { return "" }
        var n = index
        var label = ""
        repeat {
            let remainder = n % 26
            if let scalar = UnicodeScalar(65 + remainder) {
                label = String(scalar) + label
            }
            n = (n / 26) - 1
        } while n >= 0
        return label
    }

    /// Parses a spreadsheet column label (`A` -> `0`, `AA` -> `26`).
    static func columnIndex(for label: String) -> Int? {
        let upper = label.uppercased()
        guard !upper.isEmpty else { return nil }
        var result = 0
        for scalar in upper.unicodeScalars {
            guard scalar.value >= 65 && scalar.value <= 90 else { return nil }
            result = result * 26 + Int(scalar.value - 64)
        }
        return result - 1
    }

    /// Parses a numeric value from a cell string, tolerating currency symbols, commas, and whitespace.
    static func parseNumber(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Strip common currency prefixes/suffixes and thousands separators.
        let cleaned = trimmed
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: "€", with: "")
            .replacingOccurrences(of: "£", with: "")
            .replacingOccurrences(of: "¥", with: "")
            .trimmingCharacters(in: .whitespaces)

        return Double(cleaned)
    }

    // MARK: - Private Evaluation

    private static func evaluateCell(
        at index: CellIndex,
        in rows: [[String]],
        cache: inout [CellIndex: String],
        visiting: inout Set<CellIndex>
    ) -> String {
        if let cached = cache[index] {
            return cached
        }
        guard index.row >= 0, index.row < rows.count,
              index.col >= 0, index.col < rows[index.row].count else {
            return ""
        }

        let raw = rows[index.row][index.col]
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("=") else {
            cache[index] = raw
            return raw
        }

        if visiting.contains(index) {
            return "#CYCLE!"
        }
        visiting.insert(index)
        defer { visiting.remove(index) }

        let result = evaluateFormula(trimmed, in: rows, cache: &cache, visiting: &visiting)
        cache[index] = result
        return result
    }

    private static func evaluateFormula(
        _ formula: String,
        in rows: [[String]],
        cache: inout [CellIndex: String],
        visiting: inout Set<CellIndex>
    ) -> String {
        let afterEquals = String(formula.dropFirst()).trimmingCharacters(in: .whitespaces)
        if let directRef = parseCellRef(afterEquals) {
            guard directRef.row >= 0, directRef.row < rows.count,
                  directRef.col >= 0, directRef.col < rows[directRef.row].count else {
                return "#REF!"
            }
            return evaluateCell(at: directRef, in: rows, cache: &cache, visiting: &visiting)
        }

        let nsFormula = formula as NSString
        let fullRange = NSRange(location: 0, length: nsFormula.length)
        guard let match = formulaRegex.firstMatch(in: formula, range: fullRange),
              match.numberOfRanges == 3 else {
            return "#ERR!"
        }

        let rawName = nsFormula.substring(with: match.range(at: 1)).uppercased()
        guard let fn = FunctionName(rawValue: rawName) else {
            return "#NAME?"
        }

        let argsString = nsFormula.substring(with: match.range(at: 2))
            .trimmingCharacters(in: .whitespaces)
        guard !argsString.isEmpty else {
            return "#ERR!"
        }

        let tokens = argsString.components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        guard !tokens.isEmpty else {
            return "#ERR!"
        }

        var values: [Double] = []
        for token in tokens {
            if token.contains(":") {
                let bounds = token.components(separatedBy: ":")
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                guard bounds.count == 2,
                      let start = parseCellRef(bounds[0]),
                      let end = parseCellRef(bounds[1]) else {
                    return "#REF!"
                }
                let rMin = min(start.row, end.row)
                let rMax = max(start.row, end.row)
                let cMin = min(start.col, end.col)
                let cMax = max(start.col, end.col)

                for r in rMin...rMax {
                    for c in cMin...cMax {
                        guard r >= 0, r < rows.count, c >= 0, c < rows[r].count else {
                            return "#REF!"
                        }
                        let val = evaluateCell(at: CellIndex(row: r, col: c), in: rows, cache: &cache, visiting: &visiting)
                        if val.hasPrefix("#") { return val }
                        if let num = parseNumber(val) {
                            values.append(num)
                        }
                    }
                }
            } else if let ref = parseCellRef(token) {
                guard ref.row >= 0, ref.row < rows.count, ref.col >= 0, ref.col < rows[ref.row].count else {
                    return "#REF!"
                }
                let val = evaluateCell(at: ref, in: rows, cache: &cache, visiting: &visiting)
                if val.hasPrefix("#") { return val }
                if let num = parseNumber(val) {
                    values.append(num)
                }
            } else if let literal = parseNumber(token) {
                values.append(literal)
            } else {
                return "#ERR!"
            }
        }

        switch fn {
        case .sum:
            let total = values.reduce(0, +)
            return formatNumber(total)
        case .avg, .average:
            guard !values.isEmpty else { return "0" }
            let total = values.reduce(0, +) / Double(values.count)
            return formatNumber(total)
        case .count:
            return "\(values.count)"
        }
    }

    private static func parseCellRef(_ token: String) -> CellIndex? {
        let nsToken = token as NSString
        let range = NSRange(location: 0, length: nsToken.length)
        guard let match = cellRefRegex.firstMatch(in: token, range: range),
              match.numberOfRanges == 3 else {
            return nil
        }

        let colStr = nsToken.substring(with: match.range(at: 1))
        let rowStr = nsToken.substring(with: match.range(at: 2))
        guard let col = columnIndex(for: colStr),
              let rowOneBased = Int(rowStr),
              rowOneBased >= 1 else {
            return nil
        }

        return CellIndex(row: rowOneBased - 1, col: col)
    }

    private static func formatNumber(_ value: Double) -> String {
        if value.isNaN || value.isInfinite {
            return "#ERR!"
        }
        // Avoid "-0"
        let normalized = abs(value) < 1e-12 ? 0.0 : value
        return numberFormatter.string(from: NSNumber(value: normalized)) ?? "\(normalized)"
    }
}
