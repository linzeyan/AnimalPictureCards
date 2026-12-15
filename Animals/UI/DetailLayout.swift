import CoreGraphics

struct DetailLayout: Equatable {
    static let padding: CGFloat = 36
    static let wideGap: CGFloat = 36
    static let tallGap: CGFloat = 28
    static let namesMinWidth: CGFloat = 340
    static let namesMinHeight: CGFloat = 400

    let wide: Bool
    let card: CGSize
    let picture: CGSize
    let namesWidth: CGFloat

    init(screen: CGSize, photoAspect: CGFloat) {
        wide = screen.width > screen.height
        let maxCard = CGSize(width: screen.width * (wide ? 0.88 : 0.86), height: screen.height * (wide ? 0.82 : 0.86))
        let inner = CGSize(width: maxCard.width - 2 * Self.padding, height: maxCard.height - 2 * Self.padding)
        if wide {
            picture = Self.fit(photoAspect, in: CGSize(width: inner.width - Self.wideGap - Self.namesMinWidth, height: inner.height))
            namesWidth = inner.width - Self.wideGap - picture.width
            card = CGSize(width: maxCard.width,
                          height: min(maxCard.height, max(picture.height, Self.namesMinHeight) + 2 * Self.padding))
        } else {
            picture = Self.fit(photoAspect, in: CGSize(width: inner.width, height: inner.height - Self.tallGap - Self.namesMinHeight))
            namesWidth = inner.width
            card = CGSize(width: maxCard.width,
                          height: min(maxCard.height, picture.height + Self.tallGap + Self.namesMinHeight + 2 * Self.padding))
        }
    }

    private static func fit(_ aspect: CGFloat, in bounds: CGSize) -> CGSize {
        bounds.width / bounds.height > aspect
            ? CGSize(width: bounds.height * aspect, height: bounds.height)
            : CGSize(width: bounds.width, height: bounds.width / aspect)
    }
}
