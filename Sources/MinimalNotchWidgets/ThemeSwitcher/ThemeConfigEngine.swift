import Foundation

public enum ThemeConfigEngine {
    // MARK: - Ghostty

    /// Ghostty の設定テキスト内の `theme = ...` 行を差し替える（コメント行は保持、未定義なら末尾へ追記）。
    public static func updateGhosttyConfig(_ content: String, themeName: String) -> String {
        let replacementLine = "theme = \(themeName)"
        if content.isEmpty {
            return "\(replacementLine)\n"
        }

        let hasTrailingNewline = content.hasSuffix("\n")
        var lines = content.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        if hasTrailingNewline, lines.last == "" {
            lines.removeLast()
        }

        var replaced = false
        for index in lines.indices {
            if isGhosttyThemeLine(lines[index]) {
                lines[index] = replacementLine
                replaced = true
            }
        }

        if !replaced {
            lines.append(replacementLine)
        }

        return lines.joined(separator: "\n") + (hasTrailingNewline || !replaced ? "\n" : "")
    }

    private static func isGhosttyThemeLine(_ line: String) -> Bool {
        let trimmed = line.drop(while: { $0 == " " || $0 == "\t" })
        guard !trimmed.hasPrefix("#") else { return false }
        guard trimmed.hasPrefix("theme") else { return false }
        let afterKey = trimmed.dropFirst("theme".count).drop(while: { $0 == " " || $0 == "\t" })
        return afterKey.first == "="
    }

    // MARK: - VS Code (JSONC対応)

    /// VS Code の `settings.json`（JSONC）のコメント・書式を保持したまま配色テーマ関連キーを更新する。
    public static func updateVSCodeSettings(
        _ content: String,
        themeName: String,
        appearance: ThemeAppearance
    ) -> String {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return """
            {
                "workbench.colorTheme": \(jsonEncodedString(themeName))
            }
            """
        }

        var updated = content
        let encodedTheme = jsonEncodedString(themeName)

        // 1. workbench.colorTheme を更新（無ければ挿入）
        updated = upsertTopLevelJSONProperty(
            in: updated,
            key: "workbench.colorTheme",
            rawValue: encodedTheme
        )

        // 2. OS自動検出が有効だと手動選択したライト/ダークが上書きされるため false へ切り替える
        if let autoDetectRange = findTopLevelJSONPropertyValueRange(
            in: updated,
            key: "window.autoDetectColorScheme"
        ) {
            let currentValue = updated[autoDetectRange].trimmingCharacters(in: .whitespacesAndNewlines)
            if currentValue == "true" {
                updated.replaceSubrange(autoDetectRange, with: "false")
            }
        }

        // 3. 対応する preferredDark / preferredLight が設定済みなら合わせて更新する
        let preferredKey = appearance == .dark
            ? "workbench.preferredDarkColorTheme"
            : "workbench.preferredLightColorTheme"
        if let preferredRange = findTopLevelJSONPropertyValueRange(in: updated, key: preferredKey) {
            updated.replaceSubrange(preferredRange, with: encodedTheme)
        }

        return updated
    }

    /// トップレベルオブジェクトの指定キーの値を置換、存在しない場合は末尾プロパティ直後に挿入する。
    static func upsertTopLevelJSONProperty(
        in content: String,
        key: String,
        rawValue: String
    ) -> String {
        if let valueRange = findTopLevelJSONPropertyValueRange(in: content, key: key) {
            var copy = content
            copy.replaceSubrange(valueRange, with: rawValue)
            return copy
        }

        guard let closingBraceIndex = findTopLevelClosingBraceIndex(in: content) else {
            return content
        }

        var copy = content
        let beforeClosing = copy[..<closingBraceIndex]
        let indent = detectPropertyIndent(in: content)

        guard let openingBraceIndex = findFirstNonCommentChar(in: content, target: "{") else {
            return content
        }

        let bodySlice = content[content.index(after: openingBraceIndex)..<closingBraceIndex]
        let hasExistingProperties = hasSignificantJSONContent(in: bodySlice)

        if !hasExistingProperties {
            let insertion = "\n\(indent)\(jsonEncodedString(key)): \(rawValue)\n"
            copy.replaceSubrange(content.index(after: openingBraceIndex)..<closingBraceIndex, with: insertion)
            return copy
        }

        guard let lastTokenIndex = findLastSignificantCharIndex(in: beforeClosing) else {
            return content
        }

        let needsComma = copy[lastTokenIndex] != ","
        let afterToken = copy.index(after: lastTokenIndex)

        // 同じ行に末尾コメントがある場合はコメントを元の行へ残し、改行後に新キーを挿入する
        let lineEnd = copy[afterToken..<closingBraceIndex].firstIndex(of: "\n") ?? closingBraceIndex
        let propertyLine = "\n\(indent)\(jsonEncodedString(key)): \(rawValue)"
        copy.insert(contentsOf: propertyLine, at: lineEnd)
        if needsComma {
            copy.insert(",", at: afterToken)
        }
        return copy
    }

    static func findTopLevelJSONPropertyValueRange(in content: String, key targetKey: String) -> Range<String.Index>? {
        var index = content.startIndex
        let end = content.endIndex
        var braceDepth = 0
        var bracketDepth = 0

        while index < end {
            if let next = skipWhitespaceAndComments(in: content, from: index) {
                index = next
                if index >= end { break }
            }

            let ch = content[index]
            switch ch {
            case "{":
                braceDepth += 1
                index = content.index(after: index)
            case "}":
                braceDepth = max(0, braceDepth - 1)
                index = content.index(after: index)
            case "[":
                bracketDepth += 1
                index = content.index(after: index)
            case "]":
                bracketDepth = max(0, bracketDepth - 1)
                index = content.index(after: index)
            case "\"":
                guard let (decoded, afterString) = readJSONString(in: content, from: index) else {
                    return nil
                }
                index = afterString

                if braceDepth == 1 && bracketDepth == 0 {
                    let afterKey = skipWhitespaceAndComments(in: content, from: index) ?? index
                    if afterKey < end && content[afterKey] == ":" {
                        let valueStart = skipWhitespaceAndComments(
                            in: content,
                            from: content.index(after: afterKey)
                        ) ?? content.index(after: afterKey)
                        guard let valueEnd = scanJSONValueEnd(in: content, from: valueStart) else {
                            return nil
                        }
                        if decoded == targetKey {
                            return valueStart..<valueEnd
                        }
                        index = valueEnd
                    }
                }
            default:
                index = content.index(after: index)
            }
        }

        return nil
    }

    private static func findFirstNonCommentChar(in content: String, target: Character) -> String.Index? {
        var index = content.startIndex
        while index < content.endIndex {
            index = skipWhitespaceAndComments(in: content, from: index) ?? index
            if index >= content.endIndex { return nil }
            if content[index] == target { return index }
            index = content.index(after: index)
        }
        return nil
    }

    private static func findTopLevelClosingBraceIndex(in content: String) -> String.Index? {
        var index = content.startIndex
        let end = content.endIndex
        var braceDepth = 0

        while index < end {
            index = skipWhitespaceAndComments(in: content, from: index) ?? index
            if index >= end { break }
            let ch = content[index]
            if ch == "\"" {
                guard let (_, after) = readJSONString(in: content, from: index) else { return nil }
                index = after
                continue
            }
            if ch == "{" {
                braceDepth += 1
            } else if ch == "}" {
                braceDepth -= 1
                if braceDepth == 0 {
                    return index
                }
            }
            index = content.index(after: index)
        }
        return nil
    }

    private static func hasSignificantJSONContent(in slice: Substring) -> Bool {
        var index = slice.startIndex
        while index < slice.endIndex {
            index = skipWhitespaceAndComments(in: slice, from: index) ?? index
            if index < slice.endIndex {
                return true
            }
        }
        return false
    }

    private static func findLastSignificantCharIndex(in slice: Substring) -> String.Index? {
        var index = slice.startIndex
        var lastSignificant: String.Index?
        while index < slice.endIndex {
            index = skipWhitespaceAndComments(in: slice, from: index) ?? index
            if index >= slice.endIndex { break }
            if slice[index] == "\"" {
                guard let (_, after) = readJSONString(in: slice, from: index) else { break }
                lastSignificant = slice.index(before: after)
                index = after
            } else {
                lastSignificant = index
                index = slice.index(after: index)
            }
        }
        return lastSignificant
    }

    private static func detectPropertyIndent(in content: String) -> String {
        for line in content.split(separator: "\n") {
            let leading = line.prefix(while: { $0 == " " || $0 == "\t" })
            let rest = line.dropFirst(leading.count)
            if !leading.isEmpty && rest.hasPrefix("\"") {
                return String(leading)
            }
        }
        return "    "
    }

    private static func skipWhitespaceAndComments<S: StringProtocol>(
        in text: S,
        from start: S.Index
    ) -> S.Index? where S.Index == String.Index {
        var index = start
        let end = text.endIndex

        while index < end {
            let ch = text[index]
            if ch == " " || ch == "\t" || ch == "\n" || ch == "\r" {
                index = text.index(after: index)
                continue
            }

            if ch == "/" {
                let next = text.index(after: index)
                if next < end && text[next] == "/" {
                    index = text.index(after: next)
                    while index < end && text[index] != "\n" {
                        index = text.index(after: index)
                    }
                    continue
                }
                if next < end && text[next] == "*" {
                    index = text.index(after: next)
                    while index < end {
                        if text[index] == "*" {
                            let starNext = text.index(after: index)
                            if starNext < end && text[starNext] == "/" {
                                index = text.index(after: starNext)
                                break
                            }
                        }
                        index = text.index(after: index)
                    }
                    continue
                }
            }

            break
        }

        return index
    }

    private static func readJSONString<S: StringProtocol>(
        in text: S,
        from start: S.Index
    ) -> (String, S.Index)? where S.Index == String.Index {
        guard start < text.endIndex, text[start] == "\"" else { return nil }
        var index = text.index(after: start)
        var result = ""

        while index < text.endIndex {
            let ch = text[index]
            if ch == "\\" {
                let next = text.index(after: index)
                guard next < text.endIndex else { return nil }
                let escaped = text[next]
                switch escaped {
                case "\"": result.append("\"")
                case "\\": result.append("\\")
                case "/": result.append("/")
                case "n": result.append("\n")
                case "r": result.append("\r")
                case "t": result.append("\t")
                default:
                    result.append(escaped)
                }
                index = text.index(after: next)
                continue
            }
            if ch == "\"" {
                return (result, text.index(after: index))
            }
            result.append(ch)
            index = text.index(after: index)
        }
        return nil
    }

    private static func scanJSONValueEnd(in content: String, from start: String.Index) -> String.Index? {
        guard start < content.endIndex else { return nil }
        let first = content[start]

        if first == "\"" {
            return readJSONString(in: content, from: start)?.1
        }

        if first == "{" || first == "[" {
            let open = first
            let close: Character = first == "{" ? "}" : "]"
            var depth = 0
            var index = start
            while index < content.endIndex {
                index = skipWhitespaceAndComments(in: content, from: index) ?? index
                if index >= content.endIndex { return nil }
                let ch = content[index]
                if ch == "\"" {
                    guard let (_, after) = readJSONString(in: content, from: index) else { return nil }
                    index = after
                    continue
                }
                if ch == open {
                    depth += 1
                } else if ch == close {
                    depth -= 1
                    if depth == 0 {
                        return content.index(after: index)
                    }
                }
                index = content.index(after: index)
            }
            return nil
        }

        // プリミティブ（true / false / null / number）
        var index = start
        while index < content.endIndex {
            let ch = content[index]
            if ch == "," || ch == "}" || ch == "]" || ch == " " || ch == "\t" || ch == "\n" || ch == "\r" || ch == "/" {
                break
            }
            index = content.index(after: index)
        }
        return index > start ? index : nil
    }

    private static func jsonEncodedString(_ value: String) -> String {
        let escaped = value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: "\r", with: "\\r")
            .replacingOccurrences(of: "\t", with: "\\t")
        return "\"\(escaped)\""
    }

    // MARK: - ステータス整形

    public static func summarizeApplyReports(
        _ reports: [ThemeTargetReport],
        presetName: String
    ) -> ThemeStatusSummary {
        if reports.isEmpty {
            return ThemeStatusSummary(
                text: "\(presetName)（ノッチのみ更新）",
                level: .success
            )
        }

        var appliedNames: [String] = []
        var warnings: [String] = []
        var failures: [String] = []

        for report in reports {
            switch report.outcome {
            case .applied:
                appliedNames.append(report.target.displayName)
            case .appliedWithWarning(let message):
                appliedNames.append(report.target.displayName)
                warnings.append(message)
            case .skipped(let reason):
                warnings.append("\(report.target.displayName): \(reason)")
            case .failed(let reason):
                failures.append("\(report.target.displayName): \(reason)")
            }
        }

        if let firstFailure = failures.first {
            return ThemeStatusSummary(text: firstFailure, level: .error)
        }

        if let firstWarning = warnings.first {
            return ThemeStatusSummary(text: firstWarning, level: .warning)
        }

        let targetList = appliedNames.joined(separator: "・")
        return ThemeStatusSummary(
            text: "\(presetName) → \(targetList)",
            level: .success
        )
    }
}
