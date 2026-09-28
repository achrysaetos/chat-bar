import SwiftUI

/// Renders a reply block by block. Apple's parser marks each run of text with the block it belongs to,
/// and keeps inline styles (bold, code, links) on the text itself.
struct Markdown: View {
    private let blocks: [Block]

    init(_ text: String) {
        blocks = Block.parse(text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(blocks.indices, id: \.self) { index in
                view(for: blocks[index])
            }
        }
        .lineSpacing(3)
        .textSelection(.enabled)
    }

    @ViewBuilder private func view(for block: Block) -> some View {
        switch block {
        case .text(let text):
            Text(text)
        case .heading(let level, let text):
            Text(text)
                .font(.system(size: level == 1 ? 18 : level == 2 ? 16 : 14, weight: .semibold))
                .padding(.top, 6)
        case .item(let marker, let depth, let text):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(marker)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 16, alignment: .trailing)
                Text(text)
            }
            .padding(.leading, CGFloat(depth - 1) * 18)
        case .quote(let text):
            Text(text)
                .foregroundStyle(.secondary)
                .padding(.leading, 12)
                .overlay(alignment: .leading) { Capsule().fill(.quaternary).frame(width: 2) }
        case .code(let code):
            CodeBlock(code: code)
        case .table(let rows):
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                ForEach(rows.indices, id: \.self) { row in
                    GridRow {
                        ForEach(rows[row].indices, id: \.self) { column in
                            Text(rows[row][column]).fontWeight(row == 0 ? .semibold : nil)
                        }
                    }
                }
            }
        }
    }
}

private enum Block {
    case text(AttributedString)
    case heading(Int, AttributedString)
    case item(String, depth: Int, AttributedString)
    case quote(AttributedString)
    case code(String)
    case table([[AttributedString]])

    static func parse(_ markdown: String) -> [Block] {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .full, failurePolicy: .returnPartiallyParsedIfPossible)
        guard let document = try? AttributedString(markdown: markdown, options: options) else {
            return [.text(AttributedString(markdown))]
        }
        var blocks: [Block] = []
        var table: Int?
        for (intent, range) in document.runs[\.presentationIntent] {
            guard let intent else { continue }
            let text = AttributedString(document[range])
            // Innermost first, for example [paragraph, listItem, unorderedList].
            let kinds = intent.components.map(\.kind)
            switch kinds.first {
            case .header(let level):
                blocks.append(.heading(level, text))
            case .codeBlock:
                blocks.append(.code(String(text.characters).trimmingCharacters(in: .newlines)))
            case .tableCell(let column):
                let id = intent.components.first { if case .table = $0.kind { return true } else { return false } }?.identity
                if case .table(var rows) = blocks.last, id == table {
                    if column == 0 { rows.append([]) }
                    rows[rows.count - 1].append(text)
                    blocks[blocks.count - 1] = .table(rows)
                } else {
                    blocks.append(.table([[text]]))
                    table = id
                }
            default:
                blocks.append(block(for: text, in: kinds))
            }
        }
        return blocks
    }

    private static func block(for text: AttributedString, in kinds: [PresentationIntent.Kind]) -> Block {
        var depth = 0
        var ordinal: Int?
        var ordered = false
        for kind in kinds {
            switch kind {
            case .listItem(let number):
                if depth == 0 { ordinal = number }
                depth += 1
            case .orderedList where depth == 1 && ordinal != nil:
                ordered = true
            default:
                break
            }
        }
        if let ordinal {
            return .item(ordered ? "\(ordinal)." : (depth > 1 ? "◦" : "•"), depth: depth, text)
        }
        return kinds.contains(.blockQuote) ? .quote(text) : .text(text)
    }
}

func copyToPasteboard(_ text: String) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
}

private struct CodeBlock: View {
    let code: String
    @State private var hovering = false

    var body: some View {
        Text(code)
            .font(.system(size: 12.5, design: .monospaced))
            .lineSpacing(2)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(alignment: .topTrailing) {
                Button {
                    copyToPasteboard(code)
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .padding(8)
                .opacity(hovering ? 1 : 0)
            }
            .onHover { hovering = $0 }
    }
}
