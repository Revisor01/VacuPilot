import Foundation

enum Constants {
    // MARK: - GitHub API
    static let githubApiLatestReleaseUrl = "https://api.github.com/repos/Hypfer/Valetudo/releases/latest"

    // MARK: - External Links
    static let appGithubUrl = "https://github.com/Revisor01/VacuPilot"
    static let appStoreReviewURL = URL(string: "https://apps.apple.com/app/id6756815432?action=write-review")!

    // MARK: - StoreKit Product IDs
    static let supportSmallId = "de.godsapp.valetudoapp.support.small"
    static let supportMediumId = "de.godsapp.valetudoapp.support.medium"
    static let supportLargeId = "de.godsapp.valetudoapp.support.large"

    static let supportProductIds: Set<String> = [
        supportSmallId,
        supportMediumId,
        supportLargeId
    ]
}
