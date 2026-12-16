import XCTest
@testable import ValetudoApp

final class CreditsTests: XCTestCase {
    private var projectFolder: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    }

    func testLicenseTextShipsWithTheAppUnchanged() throws {
        let bundled = try XCTUnwrap(Credits.licenseText())
        let source = try String(
            contentsOf: projectFolder.deletingLastPathComponent().appendingPathComponent("LICENSE"),
            encoding: .utf8
        )
        XCTAssertEqual(bundled, source)
        XCTAssertTrue(bundled.contains("GNU AFFERO GENERAL PUBLIC LICENSE"))
    }

    func testParagraphsKeepEveryWordOfTheLicense() throws {
        let text = try XCTUnwrap(Credits.licenseText())
        let paragraphs = Credits.paragraphs(of: text)
        XCTAssertEqual(paragraphs.first, "GNU AFFERO GENERAL PUBLIC LICENSE Version 3, 19 November 2007")
        XCTAssertEqual(
            paragraphs.flatMap { $0.split(separator: " ").map(String.init) },
            text.split(whereSeparator: \.isWhitespace).map(String.init)
        )
    }

    func testEveryAssetHasACredit() throws {
        let catalog = projectFolder.appendingPathComponent("ValetudoApp/Media.xcassets")
        let files = try XCTUnwrap(FileManager.default.enumerator(at: catalog, includingPropertiesForKeys: nil))
        let assets = files.compactMap { $0 as? URL }
            .filter { ["appiconset", "imageset", "symbolset", "dataset"].contains($0.pathExtension) }
            .map { $0.deletingPathExtension().lastPathComponent }
        XCTAssertEqual(Set(assets), Set(Credits.images.map(\.asset)))
    }

    func testEverySwiftPackageHasACredit() throws {
        let project = try String(
            contentsOf: projectFolder.appendingPathComponent("ValetudoApp.xcodeproj/project.pbxproj"),
            encoding: .utf8
        )
        let references = project.components(separatedBy: "isa = XCRemoteSwiftPackageReference;").count - 1
        XCTAssertEqual(references, Credits.packages.count)
    }
}
