import Foundation

// Content of the "Image credits and licenses" page; CreditsTests fails when an asset or package is missing here.
enum Credits {
    struct ImageCredit: Equatable {
        let asset: String
        let titleKey: String
        let author: String
    }

    static let images = [
        ImageCredit(asset: "AppIcon", titleKey: "credits.app_icon", author: "Simon Luthe")
    ]

    static let packages: [String] = []

    static let copyright = "© 2025–2026 Simon Luthe"
    static let licenseName = "GNU Affero General Public License v3.0"
    static let contributorName = "Juli-L"
    static let contributorURL = URL(string: "https://github.com/Juli-L")!
    static let sourceURL = URL(string: Constants.appGithubUrl)!

    static func licenseText(in bundle: Bundle = .main) -> String? {
        guard let url = bundle.url(forResource: "LICENSE", withExtension: nil) else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    // The file is hard-wrapped at 78 columns, which breaks every other line on a phone.
    static func paragraphs(of text: String) -> [String] {
        text.components(separatedBy: "\n\n")
            .map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
            .filter { !$0.isEmpty }
    }
}
