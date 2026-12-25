import AppKit
import SwiftUI

/// Interactive Apple Numbers-inspired table editor used inside the MailKit compose popover and host app.
struct TableBuilderView: View {
    private enum EditorMode: String, CaseIterable, Identifiable {
        case grid = "Editor"
        case importer = "Import"

        var id: String { rawValue }

        var symbolName: String {
            switch self {
            case .grid: return "tablecells"
            case .importer: return "doc.on.clipboard"
            }
        }
    }

    private struct CellCoord: Hashable {
        let row: Int
        let col: Int
    }

    @StateObject private var templateStore = TableTemplateStore()

    @State private var cells: [[String]] = [
        ["Item", "Owner", "Status"],
        ["Design Review", "Alex", "Ready"],
        ["Release Notes", "Sam", "In Progress"]
    ]
    @State private var options = HTMLTableGenerator.StyleOptions()
    @State private var selectedRow: Int = 0
    @State private var selectedCol: Int = 0
    @State private var mode: EditorMode = .grid
    @State private var importText: String = ""
    @State private var importError: String?
    @State private var copiedBanner: Bool = false
    @State private var statusBanner: String?

    @State private var clipboardTablePreview: [[String]]?
    @State private var clipboardChangeCount: Int = 0
    @State private var dismissedClipboardChangeCount: Int = -1

    @State private var showingSaveTemplatePopover: Bool = false
    @State private var newTemplateName: String = ""

    @FocusState private var focusedCell: CellCoord?

    private var rowCount: Int { cells.count }
    private var colCount: Int { cells.first?.count ?? 0 }

    private var evaluatedCells: [[String]] {
        FormulaEngine.evaluateAll(rows: cells)
    }

    var body: some View {
        let evaluated = evaluatedCells

        VStack(alignment: .leading, spacing: 10) {
            headerBar
            if mode == .grid {
                toolbarBar
                if let preview = clipboardTablePreview {
                    clipboardBanner(rows: preview)
                }
                formulaBar(evaluated: evaluated)
                gridEditor(evaluated: evaluated)
            } else {
                importerView
            }
            footerBar(evaluated: evaluated)
        }
        .padding(16)
        .frame(minWidth: 560, minHeight: 420)
        .onAppear {
            refreshClipboardBanner()
        }
        .onChange(of: mode) { newMode in
            if newMode == .grid {
                refreshClipboardBanner()
            }
        }
        .onChange(of: focusedCell) { newValue in
            if let coord = newValue {
                selectedRow = coord.row
                selectedCol = coord.col
            }
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 10) {
            Label("Tables", systemImage: "tablecells")
                .font(.headline)

            Text("\(rowCount) × \(colCount)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Color(nsColor: .quaternaryLabelColor).opacity(0.25))
                .clipShape(Capsule())

            Spacer()

            templatesMenu

            Picker("", selection: $mode) {
                ForEach(EditorMode.allCases) { item in
                    Label(item.rawValue, systemImage: item.symbolName)
                        .tag(item)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
        }
    }

    private var templatesMenu: some View {
        Menu {
            Button {
                newTemplateName = ""
                showingSaveTemplatePopover = true
            } label: {
                Label("Save Current as Template…", systemImage: "square.and.arrow.down")
            }

            if !templateStore.savedTemplates.isEmpty {
                Divider()
                Section("Saved Templates") {
                    ForEach(templateStore.savedTemplates) { template in
                        Menu(template.name) {
                            Button {
                                applyTemplate(template)
                            } label: {
                                Label("Load Template", systemImage: "arrow.down.doc")
                            }

                            Button(role: .destructive) {
                                templateStore.deleteTemplate(id: template.id)
                            } label: {
                                Label("Delete Template", systemImage: "trash")
                            }
                        }
                    }
                }
            }

            Divider()

            Section("Built-in Templates") {
                ForEach(TableTemplateStore.builtInTemplates) { template in
                    Button(template.name) {
                        applyTemplate(template)
                    }
                }
            }
        } label: {
            Label("Templates", systemImage: "rectangle.stack")
        }
        .menuStyle(.borderedButton)
        .controlSize(.small)
        .fixedSize()
        .popover(isPresented: $showingSaveTemplatePopover, arrowEdge: .bottom) {
            saveTemplatePopover
        }
    }

    private var saveTemplatePopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Save Table Template")
                .font(.headline)

            TextField("Template name", text: $newTemplateName)
                .textFieldStyle(.roundedBorder)
                .frame(width: 220)
                .onSubmit {
                    commitSaveTemplate()
                }

            HStack {
                Spacer()
                Button("Cancel") {
                    showingSaveTemplatePopover = false
                }
                .keyboardShortcut(.cancelAction)

                Button("Save") {
                    commitSaveTemplate()
                }
                .buttonStyle(.borderedProminent)
                .disabled(newTemplateName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(14)
    }

    // MARK: - Toolbar

    private var toolbarBar: some View {
        HStack(spacing: 8) {
            ControlGroup {
                Button { insertRow(at: selectedRow) } label: {
                    Image(systemName: "arrow.up.to.line")
                }
                .help("Insert Row Above")
                .accessibilityLabel("Insert Row Above")

                Button { insertRow(at: selectedRow + 1) } label: {
                    Image(systemName: "arrow.down.to.line")
                }
                .help("Insert Row Below")
                .accessibilityLabel("Insert Row Below")

                Button { deleteRow(at: selectedRow) } label: {
                    Image(systemName: "minus")
                }
                .disabled(rowCount <= 1)
                .help("Delete Selected Row")
                .accessibilityLabel("Delete Selected Row")
            }

            ControlGroup {
                Button { insertColumn(at: selectedCol) } label: {
                    Image(systemName: "arrow.left.to.line")
                }
                .help("Insert Column Left")
                .accessibilityLabel("Insert Column Left")

                Button { insertColumn(at: selectedCol + 1) } label: {
                    Image(systemName: "arrow.right.to.line")
                }
                .help("Insert Column Right")
                .accessibilityLabel("Insert Column Right")

                Button { deleteColumn(at: selectedCol) } label: {
                    Image(systemName: "minus")
                }
                .disabled(colCount <= 1)
                .help("Delete Selected Column")
                .accessibilityLabel("Delete Selected Column")
            }

            Picker("Alignment", selection: $options.alignment) {
                ForEach(HTMLTableGenerator.CellAlignment.allCases) { alignment in
                    Image(systemName: alignment.symbolName)
                        .tag(alignment)
                        .accessibilityLabel("Align \(alignment.rawValue)")
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityLabel("Text Alignment")
            .fixedSize()

            Button {
                pasteTableFromClipboard()
            } label: {
                Image(systemName: "doc.on.clipboard")
            }
            .keyboardShortcut("v", modifiers: [.command, .shift])
            .help("Paste CSV, TSV, or Markdown Table (⌘⇧V)")
            .accessibilityLabel("Paste Table from Clipboard")

            formulaInsertMenu

            Spacer()

            Menu {
                Section("Table Style") {
                    ForEach(HTMLTableGenerator.TableTheme.allCases) { theme in
                        Button {
                            options.theme = theme
                        } label: {
                            if options.theme == theme {
                                Label(theme.rawValue, systemImage: "checkmark")
                            } else {
                                Text(theme.rawValue)
                            }
                        }
                    }
                }

                Divider()

                Toggle("Header Row", isOn: $options.hasHeaderRow)
                Toggle("Cell Borders", isOn: $options.showBorders)
                Toggle("Zebra Stripes", isOn: $options.zebraStriping)

                Divider()

                Button(role: .destructive) {
                    clearAllCells()
                } label: {
                    Label("Clear All Cells", systemImage: "eraser")
                }
            } label: {
                Label(options.theme.rawValue, systemImage: "paintbrush")
            }
            .menuStyle(.borderedButton)
            .fixedSize()
        }
        .controlSize(.small)
    }

    private var formulaInsertMenu: some View {
        Menu {
            Section("Insert Column Formula") {
                Button("=SUM(…) Above") {
                    insertColumnFormula(named: "SUM")
                }
                Button("=AVG(…) Above") {
                    insertColumnFormula(named: "AVG")
                }
                Button("=COUNT(…) Above") {
                    insertColumnFormula(named: "COUNT")
                }
            }

            Divider()

            Text("Examples: =SUM(B2:B4), =AVG(B2,C2), =COUNT(A2:A5)")
        } label: {
            Image(systemName: "function")
        }
        .menuStyle(.borderedButton)
        .help("Insert Formula (SUM, AVG, COUNT)")
        .accessibilityLabel("Insert Formula")
        .fixedSize()
    }

    // MARK: - Smart Clipboard Banner

    private func clipboardBanner(rows: [[String]]) -> some View {
        let cols = rows.first?.count ?? 0
        return HStack(spacing: 8) {
            Image(systemName: "doc.on.clipboard.fill")
                .foregroundStyle(Color.accentColor)
                .font(.caption)

            Text("Clipboard table detected (\(rows.count) × \(cols))")
                .font(.caption)
                .foregroundStyle(.primary)

            Spacer()

            Button("Paste as Table") {
                applyParsedRows(rows, sourceLabel: "Pasted \(rows.count) × \(cols) table")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.mini)

            Button {
                dismissedClipboardChangeCount = clipboardChangeCount
                clipboardTablePreview = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("Dismiss")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.accentColor.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Color.accentColor.opacity(0.25), lineWidth: 1)
        )
    }

    // MARK: - Formula Bar

    private func formulaBar(evaluated: [[String]]) -> some View {
        let colLabel = FormulaEngine.columnLabel(for: selectedCol)
        let refLabel = "\(colLabel)\(selectedRow + 1)"
        let raw = (selectedRow < cells.count && selectedCol < cells[selectedRow].count)
            ? cells[selectedRow][selectedCol]
            : ""
        let isFormula = FormulaEngine.isFormula(raw)
        let result = (selectedRow < evaluated.count && selectedCol < evaluated[selectedRow].count)
            ? evaluated[selectedRow][selectedCol]
            : ""

        return HStack(spacing: 8) {
            Text(refLabel)
                .font(.caption.monospaced().weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(minWidth: 28)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color(nsColor: .controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .stroke(Color(nsColor: .separatorColor), lineWidth: 0.75)
                )

            Image(systemName: "function")
                .font(.caption)
                .foregroundStyle(isFormula ? Color.accentColor : .secondary)

            TextField("Value or formula (e.g. =SUM(B2:B4))", text: bindingForCell(row: selectedRow, col: selectedCol))
                .textFieldStyle(.plain)
                .font(.caption.monospaced())

            if isFormula {
                Text("→ \(result)")
                    .font(.caption.monospacedDigit().weight(.medium))
                    .foregroundStyle(result.hasPrefix("#") ? .red : .secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color(nsColor: .quaternaryLabelColor).opacity(0.2))
                    .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Color(nsColor: .textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Color(nsColor: .separatorColor), lineWidth: 0.75)
        )
    }

    // MARK: - Grid Editor

    private func gridEditor(evaluated: [[String]]) -> some View {
        ScrollView([.horizontal, .vertical]) {
            VStack(spacing: 0) {
                // Column letters header (A, B, C, ...)
                HStack(spacing: 0) {
                    Color(nsColor: .controlBackgroundColor).opacity(0.75)
                        .frame(width: 28, height: 22)
                        .overlay(alignment: .trailing) {
                            Rectangle()
                                .fill(Color(nsColor: .separatorColor))
                                .frame(width: 1)
                        }

                    ForEach(0..<colCount, id: \.self) { col in
                        Text(FormulaEngine.columnLabel(for: col))
                            .font(.caption2.monospaced().weight(.medium))
                            .foregroundStyle(col == selectedCol ? Color.accentColor : .secondary)
                            .frame(minWidth: 112, maxWidth: .infinity)
                            .frame(height: 22)
                            .background(Color(nsColor: .controlBackgroundColor).opacity(0.75))

                        if col < colCount - 1 {
                            Rectangle()
                                .fill(Color(nsColor: .separatorColor))
                                .frame(width: 1, height: 22)
                        }
                    }
                }

                Rectangle()
                    .fill(Color(nsColor: .separatorColor))
                    .frame(height: 1)

                ForEach(0..<rowCount, id: \.self) { row in
                    HStack(spacing: 0) {
                        // Row number gutter (1, 2, 3, ...)
                        Text("\(row + 1)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(row == selectedRow ? Color.accentColor : .secondary)
                            .frame(width: 28)
                            .frame(maxHeight: .infinity)
                            .background(Color(nsColor: .controlBackgroundColor).opacity(0.75))
                            .overlay(alignment: .trailing) {
                                Rectangle()
                                    .fill(Color(nsColor: .separatorColor))
                                    .frame(width: 1)
                            }

                        ForEach(0..<colCount, id: \.self) { col in
                            cellView(row: row, col: col, evaluated: evaluated)
                            if col < colCount - 1 {
                                verticalGridDivider(isHeader: options.hasHeaderRow && row == 0)
                            }
                        }
                    }
                    if row < rowCount - 1 {
                        horizontalGridDivider(isHeaderBottom: options.hasHeaderRow && row == 0)
                    }
                }
            }
            .background(Color(nsColor: .textBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
            )
            .padding(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func cellView(row: Int, col: Int, evaluated: [[String]]) -> some View {
        let isHeader = options.hasHeaderRow && row == 0
        let isSelected = row == selectedRow && col == selectedCol
        let coord = CellCoord(row: row, col: col)
        let isFocused = focusedCell == coord
        let raw = (row < cells.count && col < cells[row].count) ? cells[row][col] : ""
        let isFormula = FormulaEngine.isFormula(raw)
        let displayValue = (row < evaluated.count && col < evaluated[row].count) ? evaluated[row][col] : raw
        let showEvaluatedOverlay = isFormula && !isFocused

        return ZStack(alignment: frameAlignment) {
            TextField("", text: bindingForCell(row: row, col: col))
                .textFieldStyle(.plain)
                .multilineTextAlignment(options.alignment.textAlignment)
                .font(
                    isHeader
                    ? .callout.weight(.semibold)
                    : .callout
                )
                .foregroundStyle(isHeader ? options.theme.previewHeaderForeground : .primary)
                .opacity(showEvaluatedOverlay ? 0 : 1)
                .focused($focusedCell, equals: coord)

            if showEvaluatedOverlay {
                HStack(spacing: 4) {
                    if options.alignment == .trailing {
                        Spacer(minLength: 0)
                    }
                    Text(displayValue)
                        .font(
                            isHeader
                            ? .callout.weight(.semibold)
                            : .callout.monospacedDigit()
                        )
                        .foregroundStyle(
                            displayValue.hasPrefix("#")
                            ? Color.red
                            : (isHeader ? options.theme.previewHeaderForeground : .primary)
                        )
                        .lineLimit(1)
                    if options.alignment == .leading {
                        Spacer(minLength: 0)
                    }
                }
                .allowsHitTesting(false)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(minWidth: 112, maxWidth: .infinity, alignment: frameAlignment)
        .background(cellBackground(row: row, isHeader: isHeader))
        .overlay(
            Rectangle()
                .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 1.5)
        )
    }

    private var frameAlignment: Alignment {
        switch options.alignment {
        case .leading: return .leading
        case .center: return .center
        case .trailing: return .trailing
        }
    }

    private func cellBackground(row: Int, isHeader: Bool) -> Color {
        if isHeader {
            return options.theme.previewHeaderBackground
        }
        if options.zebraStriping && row % 2 == 0 {
            return Color.primary.opacity(0.035)
        }
        return Color.clear
    }

    @ViewBuilder
    private func verticalGridDivider(isHeader: Bool) -> some View {
        if options.theme == .minimal || !options.showBorders {
            Rectangle()
                .fill(Color(nsColor: .separatorColor).opacity(0.25))
                .frame(width: 1)
        } else {
            Rectangle()
                .fill(isHeader && (options.theme == .appleBlue || options.theme == .graphite)
                      ? Color.white.opacity(0.22)
                      : Color(nsColor: .separatorColor))
                .frame(width: 1)
        }
    }

    @ViewBuilder
    private func horizontalGridDivider(isHeaderBottom: Bool) -> some View {
        if isHeaderBottom && options.theme == .minimal {
            Rectangle()
                .fill(Color.primary.opacity(0.65))
                .frame(height: 1.5)
        } else if options.showBorders {
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(height: 1)
        } else {
            Rectangle()
                .fill(Color(nsColor: .separatorColor).opacity(0.25))
                .frame(height: 1)
        }
    }

    // MARK: - Importer

    private var importerView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Paste a Markdown pipe table, tab-separated spreadsheet rows, or CSV:")
                .font(.caption)
                .foregroundStyle(.secondary)

            TextEditor(text: $importText)
                .font(.callout.monospaced())
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
                )

            HStack {
                if let importError {
                    Text(importError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                Spacer()
                Button {
                    let parsed = HTMLTableGenerator.parseText(importText)
                    if !parsed.isEmpty {
                        importError = nil
                        applyParsedRows(parsed, sourceLabel: "Imported \(parsed.count) × \(parsed.first?.count ?? 0) table")
                        mode = .grid
                    } else {
                        importError = "Could not detect columns. Use tabs, commas, or Markdown pipes."
                    }
                } label: {
                    Label("Load into Editor", systemImage: "tray.and.arrow.down")
                }
                .keyboardShortcut(.return, modifiers: .command)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(importText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Footer

    private func footerBar(evaluated: [[String]]) -> some View {
        HStack {
            if copiedBanner {
                Label("Copied — press ⌘V in Mail", systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.green)
                    .transition(.opacity)
            } else if let statusBanner {
                Label(statusBanner, systemImage: "info.circle.fill")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.accentColor)
                    .transition(.opacity)
            } else {
                Text("Press ⌘↩ to copy, then ⌘V in your email.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                if HTMLTableGenerator.copyToPasteboard(rows: evaluated, options: options) {
                    clipboardTablePreview = nil
                    withAnimation(.easeInOut(duration: 0.18)) {
                        copiedBanner = true
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            copiedBanner = false
                        }
                    }
                }
            } label: {
                Label(copiedBanner ? "Copied" : "Copy Table", systemImage: copiedBanner ? "checkmark" : "doc.on.doc")
            }
            .keyboardShortcut(mode == .grid ? .return : KeyEquivalent("\0"), modifiers: .command)
            .buttonStyle(.borderedProminent)
            .disabled(mode != .grid)
        }
    }

    // MARK: - Actions & Grid Mutations

    private func refreshClipboardBanner() {
        let pasteboard = NSPasteboard.general
        let currentCount = pasteboard.changeCount
        guard currentCount != HTMLTableGenerator.lastCopiedChangeCount,
              currentCount != dismissedClipboardChangeCount,
              let text = pasteboard.string(forType: .string),
              let detected = HTMLTableGenerator.detectTabularText(text) else {
            clipboardTablePreview = nil
            return
        }
        clipboardChangeCount = currentCount
        clipboardTablePreview = detected
    }

    private func pasteTableFromClipboard() {
        guard let text = NSPasteboard.general.string(forType: .string) else {
            showStatus("Clipboard does not contain text")
            return
        }
        let parsed = HTMLTableGenerator.parseText(text)
        guard !parsed.isEmpty else {
            showStatus("Could not parse CSV, TSV, or Markdown table")
            return
        }
        applyParsedRows(parsed, sourceLabel: "Pasted \(parsed.count) × \(parsed.first?.count ?? 0) table")
    }

    private func applyParsedRows(_ rows: [[String]], sourceLabel: String) {
        cells = rows
        selectedRow = 0
        selectedCol = 0
        focusedCell = nil
        dismissedClipboardChangeCount = NSPasteboard.general.changeCount
        clipboardTablePreview = nil
        showStatus(sourceLabel)
    }

    private func applyTemplate(_ template: TableTemplate) {
        cells = template.cells
        options = template.options
        selectedRow = 0
        selectedCol = 0
        focusedCell = nil
        mode = .grid
        showStatus("Loaded “\(template.name)”")
    }

    private func commitSaveTemplate() {
        let trimmed = newTemplateName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        templateStore.saveTemplate(name: trimmed, cells: cells, options: options)
        showingSaveTemplatePopover = false
        showStatus("Saved template “\(trimmed)”")
    }

    private func insertColumnFormula(named functionName: String) {
        let colLabel = FormulaEngine.columnLabel(for: selectedCol)
        let startRow = options.hasHeaderRow && rowCount > 1 ? 2 : 1
        let endRow = max(startRow, selectedRow)

        if selectedRow == 0 && options.hasHeaderRow {
            // Append a new summary row at the bottom if user is on the header row.
            let newRowIndex = cells.count
            cells.append(Array(repeating: "", count: max(colCount, 1)))
            let rangeEnd = max(startRow, newRowIndex)
            cells[newRowIndex][selectedCol] = "=\(functionName)(\(colLabel)\(startRow):\(colLabel)\(rangeEnd))"
            selectedRow = newRowIndex
            focusedCell = CellCoord(row: newRowIndex, col: selectedCol)
        } else {
            cells[selectedRow][selectedCol] = "=\(functionName)(\(colLabel)\(startRow):\(colLabel)\(endRow))"
            focusedCell = CellCoord(row: selectedRow, col: selectedCol)
        }
    }

    private func showStatus(_ message: String) {
        withAnimation(.easeInOut(duration: 0.18)) {
            statusBanner = message
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
            withAnimation(.easeInOut(duration: 0.25)) {
                if statusBanner == message {
                    statusBanner = nil
                }
            }
        }
    }

    private func bindingForCell(row: Int, col: Int) -> Binding<String> {
        Binding(
            get: {
                guard row < cells.count, col < cells[row].count else { return "" }
                return cells[row][col]
            },
            set: { newValue in
                guard row < cells.count, col < cells[row].count else { return }
                cells[row][col] = newValue
            }
        )
    }

    private func insertRow(at index: Int) {
        let clamped = max(0, min(index, cells.count))
        cells.insert(Array(repeating: "", count: max(colCount, 1)), at: clamped)
        selectedRow = clamped
        focusedCell = CellCoord(row: clamped, col: selectedCol)
    }

    private func deleteRow(at index: Int) {
        guard cells.count > 1, index >= 0, index < cells.count else { return }
        cells.remove(at: index)
        selectedRow = min(selectedRow, cells.count - 1)
        focusedCell = CellCoord(row: selectedRow, col: selectedCol)
    }

    private func insertColumn(at index: Int) {
        let clamped = max(0, min(index, colCount))
        for r in cells.indices {
            cells[r].insert("", at: clamped)
        }
        selectedCol = clamped
        focusedCell = CellCoord(row: selectedRow, col: clamped)
    }

    private func deleteColumn(at index: Int) {
        guard colCount > 1, index >= 0, index < colCount else { return }
        for r in cells.indices {
            cells[r].remove(at: index)
        }
        selectedCol = min(selectedCol, colCount - 1)
        focusedCell = CellCoord(row: selectedRow, col: selectedCol)
    }

    private func clearAllCells() {
        cells = Array(
            repeating: Array(repeating: "", count: max(colCount, 1)),
            count: max(rowCount, 1)
        )
    }
}
