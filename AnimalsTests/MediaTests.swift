import AVFoundation
import XCTest
@testable import Animals

/// The photos and sounds are other people's work. These checks keep the app from
/// shipping a file it has no right to use, or one it fails to credit.
final class MediaTests: XCTestCase {
    private let animals = Catalog.load()
    private let credits = Catalog.credits()

    func testEveryAnimalHasAPhoto() {
        for animal in animals {
            let url = Catalog.photoURL(for: animal)
            XCTAssertNotNil(url.flatMap { UIImage(contentsOfFile: $0.path) }, "\(animal.id): no photo")
        }
    }

    /// Credits must match the files one to one: a file without a credit breaks its
    /// licence, a credit without a file means the credits page lies.
    func testCreditsMatchTheShippedFiles() {
        for animal in animals {
            let kinds = credits.filter { $0.id == animal.id }.map(\.kind)
            XCTAssertEqual(kinds.filter { $0 == .photo }.count, 1, "\(animal.id): photo credit")
            let hasSound = Catalog.soundURL(for: animal) != nil
            XCTAssertEqual(kinds.filter { $0 == .sound }.count, hasSound ? 1 : 0, "\(animal.id): sound credit")
        }
        XCTAssertEqual(Set(credits.map(\.id)).subtracting(animals.map(\.id)), [], "credits for unknown animals")
    }

    /// Only licences that allow publishing in an App Store app (guideline 5.2.1) with
    /// attribution: no NC, no ND (the clip is cut and normalised, an adaptation), no
    /// GFDL-only (its full text would have to ship), no BBC RemArc (personal, educational
    /// and research use only). Sounds may also be Mixkit's, which allows use inside apps.
    func testEveryLicenceIsFreeAndAttributed() throws {
        let photo = try NSRegularExpression(pattern: #"^(CC0( 1\.0)?|Public domain|CC BY(-SA)? [1-4]\.\d?( [a-z-]+)?)$"#)
        let sound = try NSRegularExpression(pattern: #"^(CC0( 1\.0)?|Public domain|CC BY(-SA)? [1-4]\.\d?( [a-z-]+)?|Mixkit Sound Effects Free License)$"#)
        for credit in credits {
            let range = NSRange(credit.license.startIndex..., in: credit.license)
            let allowed = credit.kind == .photo ? photo : sound
            XCTAssertNotNil(allowed.firstMatch(in: credit.license, range: range), "\(credit.id) \(credit.kind): \(credit.license)")
            let host = credit.kind == .photo ? "https://commons.wikimedia.org/" : "https://"
            XCTAssertTrue(credit.source.hasPrefix(host), "\(credit.id): \(credit.source)")
            if credit.license.hasPrefix("CC BY") {
                XCTAssertFalse(credit.author.isEmpty, "\(credit.id) \(credit.kind): CC BY needs the author")
                XCTAssertFalse(credit.licenseUrl.isEmpty, "\(credit.id) \(credit.kind): CC BY needs the licence link")
            }
        }
    }

    /// A sound is a short call a child can wait for, not a field recording.
    func testSoundsAreShortClips() throws {
        for animal in animals {
            guard let url = Catalog.soundURL(for: animal) else { continue }
            let player = try AVAudioPlayer(contentsOf: url)
            XCTAssertGreaterThan(player.duration, 0.5, animal.id)
            XCTAssertLessThanOrEqual(player.duration, 3.6, animal.id)
        }
    }
}
