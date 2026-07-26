import SwiftUI
import UniformTypeIdentifiers
import ControlChart
import ControlChartStore
import ControlChartRendering

/// Export options for a metric: CSV (free) and PDF (paid).
public struct ExportView: View {

    let metricName: String
    let metricUnit: String
    let result: IMRResult?
    let specialCauses: [SpecialCauseFlag]
    let dataPoints: [DataPointRecord]
    let investigations: [InvestigationRecord]

    @Environment(\.dismiss) private var dismiss
    @State private var showingShareSheet = false
    @State private var shareData: Data? = nil
    @State private var shareURL: URL? = nil
    @State private var exportError: String? = nil
    @State private var isExporting = false
    @State private var isPaidUser = false  // TODO: wire to StoreKit

    public init(
        metricName: String,
        metricUnit: String,
        result: IMRResult?,
        specialCauses: [SpecialCauseFlag],
        dataPoints: [DataPointRecord],
        investigations: [InvestigationRecord]
    ) {
        self.metricName = metricName
        self.metricUnit = metricUnit
        self.result = result
        self.specialCauses = specialCauses
        self.dataPoints = dataPoints
        self.investigations = investigations
    }

    public var body: some View {
        NavigationStack {
            List {
                // CSV Export (free)
                Section {
                    Button(action: exportCSV) {
                        HStack {
                            Image(systemName: "doc.text")
                                .foregroundColor(.green)
                            VStack(alignment: .leading) {
                                Text("Export CSV")
                                    .font(.headline)
                                Text("\(dataPoints.count) data points")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .disabled(dataPoints.isEmpty || isExporting)
                } header: {
                    Text("Free")
                } footer: {
                    Text("Export raw data as comma-separated values.")
                }

                // PDF Export (paid)
                Section {
                    Button(action: exportPDF) {
                        HStack {
                            Image(systemName: "doc.richtext")
                                .foregroundColor(isPaidUser ? .blue : .gray)
                            VStack(alignment: .leading) {
                                Text("Export PDF Report")
                                    .font(.headline)
                                if !isPaidUser {
                                    Text("Requires subscription")
                                        .font(.caption)
                                        .foregroundColor(.orange)
                                } else {
                                    Text("Chart + data + investigations")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            Spacer()
                            if isPaidUser {
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            } else {
                                Image(systemName: "lock.fill")
                                    .font(.caption)
                                    .foregroundColor(.orange)
                            }
                        }
                    }
                    .disabled(dataPoints.isEmpty || isExporting || !isPaidUser)
                } header: {
                    Text("Paid")
                } footer: {
                    Text("Professional report with control chart, data table, and investigation summaries.")
                }

                // Error
                if let error = exportError {
                    Section {
                        Text(error)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }

                // Loading
                if isExporting {
                    Section {
                        HStack {
                            ProgressView()
                            Text("Generating export...")
                                .foregroundColor(.secondary)
                                .padding(.leading, 8)
                        }
                    }
                }
            }
            .navigationTitle("Export")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .sheet(isPresented: $showingShareSheet) {
                if let data = shareData {
                    let fileName = metricName.replacingOccurrences(of: " ", with: "_")
                    ShareSheet(items: [data])
                } else if let url = shareURL {
                    ShareSheet(items: [url])
                }
            }
        }
    }

    // MARK: - CSV Export

    private func exportCSV() {
        isExporting = true
        exportError = nil

        let csv = CSVExporter.export(records: dataPoints)
        guard let data = csv.data(using: .utf8) else {
            exportError = "Failed to encode CSV data"
            isExporting = false
            return
        }

        shareData = data
        isExporting = false
        showingShareSheet = true
    }

    // MARK: - PDF Export

    private func exportPDF() {
        guard isPaidUser else {
            exportError = "PDF export requires a subscription."
            return
        }
        guard let result = result else {
            exportError = "No control chart data available."
            return
        }

        isExporting = true
        exportError = nil

        do {
            let pdfData = try PDFReportGenerator.generate(
                metricName: metricName,
                metricUnit: metricUnit,
                result: result,
                specialCauses: specialCauses,
                dataPoints: dataPoints,
                investigations: investigations
            )
            shareData = pdfData
            isExporting = false
            showingShareSheet = true
        } catch {
            exportError = error.localizedDescription
            isExporting = false
        }
    }
}
