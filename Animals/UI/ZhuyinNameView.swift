import SwiftUI

/// Characters with zhuyin typeset the way Taiwanese textbooks do: a vertical column to
/// the right of each character, tone marks beside the column, the neutral dot on top.
struct ZhuyinNameView: View {
    let animal: Animal
    var size: CGFloat = 96

    var body: some View {
        HStack(alignment: .center, spacing: size * 0.08) {
            ForEach(Array(animal.zhuyinPairs.enumerated()), id: \.offset) { _, pair in
                HStack(alignment: .center, spacing: size * 0.04) {
                    // fixedSize: a squeezed Text clips its glyph instead of shrinking it.
                    Text(pair.character)
                        .font(.system(size: size, weight: .bold, design: .rounded))
                        .fixedSize()
                    if let syllable = ZhuyinSyllable(pair.syllable) {
                        ZhuyinColumn(syllable: syllable, size: size * 0.3)
                    }
                }
            }
        }
        .foregroundColor(Theme.ink)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(animal.zh)
    }
}

private struct ZhuyinColumn: View {
    let syllable: ZhuyinSyllable
    let size: CGFloat

    var body: some View {
        // Second to fourth tone marks sit beside the last symbol, as in print; the
        // glyphs are drawn high in their box, so sharing its baseline puts them there.
        // The hidden mark keeps every column the same width, toned or not.
        HStack(alignment: .lastTextBaseline, spacing: 0) {
            VStack(spacing: -size * 0.12) {
                if syllable.tone == .neutral {
                    Text("˙").font(.system(size: size, weight: .bold))
                }
                ForEach(Array(syllable.symbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol).font(.system(size: size, weight: .medium))
                }
            }
            if let mark = syllable.tone.mark, syllable.tone != .neutral {
                // Raised to the upper half of the last symbol, where print puts it.
                Text(mark).font(.system(size: size * 0.9, weight: .bold))
                    .offset(y: -size * 0.3)
            } else {
                Text("ˊ").font(.system(size: size * 0.9)).hidden()
            }
        }
        .fixedSize()
    }
}
