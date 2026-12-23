import SwiftUI
import UIKit

enum CapturePalette {
    static let adaptiveIndigo = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.56, green: 0.58, blue: 1.0, alpha: 1)
            : UIColor.systemIndigo
    })

    static func methodColor(_ method: String) -> Color {
        switch method.uppercased() {
        case "GET": return .blue
        case "POST": return .green
        case "PUT": return .orange
        case "PATCH": return .purple
        case "DELETE": return .red
        case "HEAD", "OPTIONS": return .teal
        case "CONNECT": return adaptiveIndigo
        default: return .secondary
        }
    }

    static func statusColor(status: Int, hasError: Bool) -> Color {
        if status == 0 || (hasError && status < 400) {
            return .red
        }
        switch status {
        case 200..<300: return .green
        case 300..<400: return .blue
        case 400..<500: return .orange
        case 500..<600: return .red
        default: return .secondary
        }
    }

    static func contentTypeColor(_ tag: String) -> Color {
        switch tag {
        case "JSON": return adaptiveIndigo
        case "HTML": return .orange
        case "JS": return .yellow
        case "CSS": return .cyan
        case "IMG", "VID", "AUD": return .pink
        case "XML", "PROTO": return .purple
        default: return .secondary
        }
    }
}

struct MethodBadge: View {
    let method: String

    private var color: Color {
        CapturePalette.methodColor(method)
    }

    var body: some View {
        Text(method.uppercased())
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
    }
}

struct StatusBadge: View {
    let status: Int
    let hasError: Bool

    private var label: String {
        status > 0 ? "\(status)" : "ERR"
    }

    private var color: Color {
        CapturePalette.statusColor(status: status, hasError: hasError)
    }

    var body: some View {
        Text(label)
            .font(.system(size: 12, weight: .semibold, design: .monospaced))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
    }
}

struct ContentTypeBadge: View {
    let tag: String

    var body: some View {
        Text(tag)
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 5)
            .padding(.vertical, 1.5)
            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }
}

// MARK: - Copy Toast Overlay

struct CopyToastModifier: ViewModifier {
    @Binding var message: String?

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let message {
                Text(message)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(.regularMaterial, in: Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
                    )
                    .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
                    .padding(.bottom, 20)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: message)
    }
}

extension View {
    func copyToast(message: Binding<String?>) -> some View {
        modifier(CopyToastModifier(message: message))
    }
}

@MainActor
final class ToastController: ObservableObject {
    @Published var message: String?
    private var dismissTask: Task<Void, Never>?

    func copy(_ text: String, label: String = "Copied") {
        UIPasteboard.general.string = text
        Haptics.selection()
        dismissTask?.cancel()
        message = label
        dismissTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            self?.message = nil
        }
    }
}

// MARK: - JSON Syntax Highlighter

enum JSONSyntaxHighlighter {
    static func highlight(_ source: String) -> AttributedString {
        var result = AttributedString()
        let chars = Array(source)
        let count = chars.count
        var i = 0

        let keyColor = CapturePalette.adaptiveIndigo
        let stringColor = Color(UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.45, green: 0.85, blue: 0.55, alpha: 1)
                : UIColor(red: 0.08, green: 0.52, blue: 0.24, alpha: 1)
        })
        let numberColor = Color.orange
        let keywordColor = Color.purple
        let punctuationColor = Color.secondary

        while i < count {
            let ch = chars[i]

            if ch == "\"" {
                let start = i
                i += 1
                while i < count {
                    if chars[i] == "\\" && i + 1 < count {
                        i += 2
                        continue
                    }
                    if chars[i] == "\"" {
                        i += 1
                        break
                    }
                    i += 1
                }
                let token = String(chars[start..<i])

                var lookahead = i
                while lookahead < count && (chars[lookahead] == " " || chars[lookahead] == "\t") {
                    lookahead += 1
                }
                let isKey = lookahead < count && chars[lookahead] == ":"

                var piece = AttributedString(token)
                piece.foregroundColor = isKey ? keyColor : stringColor
                result.append(piece)
                continue
            }

            if ch == "-" || ch.isNumber {
                let start = i
                i += 1
                while i < count && (chars[i].isNumber || chars[i] == "." || chars[i] == "e" || chars[i] == "E" || chars[i] == "+" || chars[i] == "-") {
                    i += 1
                }
                var piece = AttributedString(String(chars[start..<i]))
                piece.foregroundColor = numberColor
                result.append(piece)
                continue
            }

            if ch == "t" || ch == "f" || ch == "n" {
                let remaining = count - i
                if remaining >= 4, String(chars[i..<(i + 4)]) == "true" {
                    var piece = AttributedString("true")
                    piece.foregroundColor = keywordColor
                    result.append(piece)
                    i += 4
                    continue
                }
                if remaining >= 5, String(chars[i..<(i + 5)]) == "false" {
                    var piece = AttributedString("false")
                    piece.foregroundColor = keywordColor
                    result.append(piece)
                    i += 5
                    continue
                }
                if remaining >= 4, String(chars[i..<(i + 4)]) == "null" {
                    var piece = AttributedString("null")
                    piece.foregroundColor = keywordColor
                    result.append(piece)
                    i += 4
                    continue
                }
            }

            let start = i
            i += 1
            while i < count {
                let next = chars[i]
                if next == "\"" || next == "-" || next.isNumber || next == "t" || next == "f" || next == "n" {
                    break
                }
                i += 1
            }
            var piece = AttributedString(String(chars[start..<i]))
            piece.foregroundColor = punctuationColor
            result.append(piece)
        }

        return result
    }
}
