import SwiftUI

struct CreditsView: View {
    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: Credits.licenseName)
                        .font(.headline)
                    Text(verbatim: Credits.copyright)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                NavigationLink {
                    LicenseTextView()
                } label: {
                    Label(String(localized: "credits.license_text"), systemImage: "doc.text")
                }
                Link(destination: Credits.sourceURL) {
                    Label(String(localized: "credits.source_code"), systemImage: "chevron.left.forwardslash.chevron.right")
                }
            } header: {
                Text(verbatim: "VacuPilot")
            } footer: {
                Text(String(localized: "credits.license_footer"))
            }

            Section {
                ForEach(Credits.images, id: \.asset) { image in
                    LabeledContent(String(localized: String.LocalizationValue(image.titleKey)), value: image.author)
                }
                LabeledContent(String(localized: "credits.symbols"), value: "SF Symbols, © Apple Inc.")
            } header: {
                Text(String(localized: "credits.images"))
            }

            Section {
                Text(String(localized: "credits.no_libraries"))
            } header: {
                Text(String(localized: "credits.libraries"))
            }

            Section {
                Link(destination: Credits.contributorURL) {
                    LabeledContent(Credits.contributorName, value: String(localized: "credits.contribution_map"))
                }
            } header: {
                Text(String(localized: "credits.contributors"))
            } footer: {
                Text(String(localized: "settings.license_footer"))
                    .padding(.top, 16)
            }
        }
        .navigationTitle(String(localized: "credits.title"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct LicenseTextView: View {
    @State private var paragraphs: [String] = []

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                    Text(verbatim: paragraph)
                        .font(.footnote)
                        .textSelection(.enabled)
                }
            }
            .padding()
        }
        .navigationTitle(String(localized: "credits.license_text"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            paragraphs = Credits.paragraphs(of: Credits.licenseText() ?? "")
        }
    }
}

#Preview {
    NavigationStack {
        CreditsView()
    }
}
