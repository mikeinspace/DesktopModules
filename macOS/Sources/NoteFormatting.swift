import AppKit

extension ScratchpadNote {
    static func movingCompletedLine(_ source:NSAttributedString, at location:Int,
                                    attributes:[NSAttributedString.Key:Any]) -> NSAttributedString {
        let text = source.string as NSString
        let range = text.lineRange(for:NSRange(location:location,length:0))
        let line = NSMutableAttributedString(attributedString:source.attributedSubstring(from:range))
        line.replaceCharacters(in:NSRange(location:0,length:1),with:"☑")
        let result = NSMutableAttributedString(attributedString:source)
        result.deleteCharacters(in:range)
        if result.length > 0 && !result.string.hasSuffix("\n") {
            result.append(NSAttributedString(string:"\n",attributes:attributes))
        }
        if !source.string.hasSuffix("\n") && line.string.hasSuffix("\n") {
            line.deleteCharacters(in:NSRange(location:line.length-1,length:1))
        }
        result.append(line)
        return result
    }

    func markdownPreview() -> NSAttributedString {
        let source = attributedText(using:[:])
        let result = NSMutableAttributedString()
        let value = text as NSString
        var offset = 0
        while offset < value.length {
            let range = value.lineRange(for:NSRange(location:offset,length:0))
            var line = value.substring(with:range).trimmingCharacters(in:.newlines)
            offset = NSMaxRange(range)
            if line.contains("\u{fffc}") {
                result.append(source.attributedSubstring(from:range))
                continue
            }
            let level = line.prefix(while: { $0 == "#" }).count
            let heading = (1...6).contains(level) && line.dropFirst(level).first == " "
            if heading { line.removeFirst(level+1) }
            if line.hasPrefix("- ") { line = "• " + line.dropFirst(2) }
            let options = AttributedString.MarkdownParsingOptions(interpretedSyntax:.inlineOnlyPreservingWhitespace)
            let parsed = (try? AttributedString(markdown:line,options:options)) ?? AttributedString(line)
            for run in parsed.runs {
                let style = run.inlinePresentationIntent ?? []
                let weight:NSFont.Weight = heading || style.contains(.stronglyEmphasized) ? .bold : .regular
                let size:CGFloat = heading ? max(15,24-CGFloat(level)*2) : 14
                var font = style.contains(.code) ? NSFont.monospacedSystemFont(ofSize:size,weight:weight) : NSFont.systemFont(ofSize:size,weight:weight)
                if style.contains(.emphasized) { font = NSFontManager.shared.convert(font,toHaveTrait:.italicFontMask) }
                var attributes:[NSAttributedString.Key:Any] = [.font:font,.foregroundColor:NSColor.labelColor]
                if let link = run.link, ["https","http"].contains(link.scheme?.lowercased() ?? "") { attributes[.link] = link }
                result.append(NSAttributedString(string:String(parsed[run.range].characters),attributes:attributes))
            }
            result.append(NSAttributedString(string:"\n"))
        }
        return result
    }
}
