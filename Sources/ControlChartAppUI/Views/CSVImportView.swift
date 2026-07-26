import SwiftUI
import UniformTypeIdentifiers
import ControlChartStore

/// Sheet for importing CSV data into the current metric.
/// Supports paste from clipboard or file picker.
public struct CSVImportView: View {

    let metricID: UUID
    let store: DuckDBControlChartStore
    let onImported: (Int) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var csvText = ""
    @State private var parsedRows: [(value: Double, timestamp: Foundation.Date?)] = []
    @State private var errorMessage: String? = nil
    @State private var isImporting = false
    @State private var showFilePicker = false
    @State private var importSuccess: Int? = nil

    public init(metricID: UUID, store: DuckDBControlChartStore, onImported: @escaping (Int) -> Void) {
        self.metricID = metricID
        self.store = store
        self.onImported = onImported
    }

    public var body: some View {
        NavigationStack {
            Form {
                // Paste or File section
                Section {
                    Button(action: pasteFromClipboard) {
                        Label("Paste from Clipboard", systemImage: "clipboard")
                    }

                    Button(action: { showFilePicker = true }) {
                        Label("Choose CSV File", systemImage: "doc.badge.plus")
                    }
                } header: {
                    Text("Import Source")
                }

                // CSV text editor
                Section {
                    TextEditor(text: $csvText)
                        .font(.body.monospaced())
                        .frame(minHeight: 120)
                        .overlay(alignment: .topLeading) {
                            if csvText.isEmpty {
                                Text("Paste CSV data here, or use the buttons above...")
                                    .foregroundColor(.secondary)
                                    .padding(.top, 8)
                                    .padding(.leading, 4)
                                    .allowsHitTesting(false)
                            }
                        }
                } header: {
                    Text("CSV Data")
                }

                // Parse & Preview
                if !csvText.isEmpty {
                    Section {
                        Button("Preview") { parseCSV() }
                            .disabled(csvText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                        if !parsedRows.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(parsedRows.count) rows parsed")
                                    .font(.headline)
                                    .foregroundColor(.green)

                                ForEach(Array(parsedRows.prefix(5).enumerated()), id: \.offset) { _, row in
                                    HStack {
                                        Text(row.value, format: .number.precision(.fractionLength(2)))
                                            .font(.body.monospacedDigit())
                                        Spacer()
                                        if let ts = row.timestamp {
                                            Text(ts, format: .dateTime)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                }
                                if parsedRows.count > 5 {
                                    Text("... and \(parsedRows.count - 5) more")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    } header: {
                        Text("Preview")
                    }
                }

                // Error
                if let error = errorMessage {
                    Section {
                        Text(error)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }

                // Import button
                if !parsedRows.isEmpty {
                    Section {
                        Button(action: importData) {
                            if isImporting {
                                ProgressView()
                            } else {
                                Label("Import \(parsedRows.count) Rows", systemImage: "arrow.down.doc")
                            }
                        }
                        .disabled(isImporting)
                        .buttonStyle(.borderedProminent)
                        .frame(maxWidth: .infinity)
                    }
                }

                // Success
                if let count = importSuccess {
                    Section {
                        VStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.largeTitle)
                                .foregroundColor(.green)
                            Text("Successfully imported \(count) data points!")
                                .font(.headline)
                            Button("Done") {
                                onImported(count)
                                dismiss()
                            }
                            .buttonStyle(.bordered)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                    }
                }
            }
            .navigationTitle("Import CSV")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .fileImporter(
                isPresented: $showFilePicker,
                allowedContentTypes: [.commaSeparatedText, .plainText],
                allowsMultipleSelection: false
            ) { result in
                handleFilePicker(result)
            }
        }
    }

    // MARK: - Paste from clipboard

    private func pasteFromClipboard() {
        #if os(iOS)
        if let string = UIPasteboard.general.string {
            csvText = string
            parseCSV()
        }
        #else
        if let string = NSPasteboard.general.string(forType: .string) {
            csvText = string
            parseCSV()
        }
        #endif
    }

    // MARK: - File picker

    private func handleFilePicker(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            do {
                csvText = try String(contentsOf: url, encoding: .utf8)
                parseCSV()
            } catch {
                errorMessage = "Failed to read file: \(error.localizedDescription)"
            }
        case .failure(let error):
            if let error = error as? CocoaError, error.code == .userCancelled {
                return  // User cancelled, not an error
            }
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Parse

    private func parseCSV() {
        errorMessage = nil
        parsedRows = []
        do {
            parsedRows = try CSVImporter.parse(csvString: csvText)
        } catch let error as CSVImportError {
            errorMessage = switch error {
            case .emptyInput: "No data found. Paste or type CSV content."
            case .missingHeader: "Missing header row. First line must include 'value' column."
            case .invalidHeader(let h): "Invalid header: '\(h)'. Need at least a 'value' column."
            case .invalidValue(let v, let row): "Row \(row + 2): '\(v)' is not a valid number."
            case .invalidDate(let d, let row): "Row \(row + 2): '\(d)' is not a valid ISO date."
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Import

    private func importData() {
        isImporting = true
        errorMessage = nil

        do {
            let count = try store.importCSV(metricID: metricID, csvString: csvText)
            importSuccess = count
        } catch {
            errorMessage = "Import failed: \(error.localizedDescription)"
        }
        isImporting = false
    }
}

#if os(macOS)
import AppKit
#endif
