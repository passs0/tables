import Foundation
import Combine

/// A reusable table layout with cell contents (including formulas) and styling options.
struct TableTemplate: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var cells: [[String]]
    var options: HTMLTableGenerator.StyleOptions
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        cells: [[String]],
        options: HTMLTableGenerator.StyleOptions,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.cells = cells
        self.options = options
        self.createdAt = createdAt
    }
}

/// Manages user-saved table templates in `UserDefaults` alongside built-in starter templates.
@MainActor
final class TableTemplateStore: ObservableObject {
    private static let storageKey = "com.tables.savedTemplates.v1"

    @Published private(set) var savedTemplates: [TableTemplate] = []

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        load()
    }

    static let builtInTemplates: [TableTemplate] = [
        TableTemplate(
            name: "Project Status",
            cells: [
                ["Deliverable", "Owner", "Status"],
                ["Design Review", "Alex", "Ready"],
                ["API Integration", "Sam", "In Progress"],
                ["QA Sign-Off", "Jordan", "Pending"]
            ],
            options: HTMLTableGenerator.StyleOptions(
                hasHeaderRow: true,
                showBorders: true,
                zebraStriping: true,
                theme: .appleBlue,
                alignment: .leading
            )
        ),
        TableTemplate(
            name: "Expense Summary (SUM)",
            cells: [
                ["Category", "Q1", "Q2"],
                ["Cloud Hosting", "420", "465"],
                ["Design Tools", "180", "180"],
                ["Travel", "650", "310"],
                ["Total", "=SUM(B2:B4)", "=SUM(C2:C4)"]
            ],
            options: HTMLTableGenerator.StyleOptions(
                hasHeaderRow: true,
                showBorders: true,
                zebraStriping: false,
                theme: .classic,
                alignment: .trailing
            )
        ),
        TableTemplate(
            name: "Meeting Action Items",
            cells: [
                ["Action Item", "Assignee", "Due Date"],
                ["Finalize Q3 roadmap", "Maya", "Friday"],
                ["Share customer deck", "Liam", "Next Tue"]
            ],
            options: HTMLTableGenerator.StyleOptions(
                hasHeaderRow: true,
                showBorders: true,
                zebraStriping: false,
                theme: .minimal,
                alignment: .leading
            )
        ),
        TableTemplate(
            name: "Comparison Matrix",
            cells: [
                ["Feature", "Standard", "Pro"],
                ["Storage", "50 GB", "500 GB"],
                ["Team Seats", "3", "Unlimited"],
                ["Priority Support", "—", "Included"]
            ],
            options: HTMLTableGenerator.StyleOptions(
                hasHeaderRow: true,
                showBorders: true,
                zebraStriping: true,
                theme: .graphite,
                alignment: .center
            )
        )
    ]

    func saveTemplate(name: String, cells: [[String]], options: HTMLTableGenerator.StyleOptions) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !cells.isEmpty else { return }

        if let existingIndex = savedTemplates.firstIndex(where: {
            $0.name.caseInsensitiveCompare(trimmed) == .orderedSame
        }) {
            savedTemplates[existingIndex].cells = cells
            savedTemplates[existingIndex].options = options
            savedTemplates[existingIndex].createdAt = Date()
        } else {
            let template = TableTemplate(name: trimmed, cells: cells, options: options)
            savedTemplates.insert(template, at: 0)
        }
        persist()
    }

    func deleteTemplate(id: UUID) {
        savedTemplates.removeAll { $0.id == id }
        persist()
    }

    private func load() {
        guard let data = defaults.data(forKey: Self.storageKey),
              let decoded = try? JSONDecoder().decode([TableTemplate].self, from: data) else {
            savedTemplates = []
            return
        }
        savedTemplates = decoded
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(savedTemplates) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}
