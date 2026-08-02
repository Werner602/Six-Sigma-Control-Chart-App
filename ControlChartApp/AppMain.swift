import SwiftUI
import ControlChartAppUI
import ControlChartStore
import DuckDB

@main
struct ControlChartApp: App {

    @StateObject private var appModel = AppModel()

    var body: some Scene {
        WindowGroup {
            if let store = appModel.store {
                MetricsListView(store: store)
            } else if let error = appModel.errorMessage {
                VStack(spacing: 16) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.largeTitle)
                        .foregroundColor(.red)
                    Text("Failed to initialize")
                        .font(.headline)
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding()
            } else {
                ProgressView("Initializing...")
            }
        }
    }
}

@MainActor
private class AppModel: ObservableObject {
    @Published var store: DuckDBControlChartStore? = nil
    @Published var errorMessage: String? = nil

    init() {
        do {
            let store = try DuckDBControlChartStore(inMemory: false)
            try store.createTablesIfNeeded()
            if ProcessInfo.processInfo.arguments.contains("-seedDemoData") {
                try store.seedDemoDataIfEmpty()
            }
            self.store = store
        } catch {
            self.errorMessage = Self.describe(error)
        }
    }

    /// Extracts a readable message from DuckDB/other errors.
    private static func describe(_ error: Error) -> String {
        if case let DatabaseError.databaseFailedToInitialize(reason: reason) = error {
            return reason ?? "Database failed to initialize"
        }
        if case DatabaseError.connectionFailedToInitialize = error {
            return "Database connection failed"
        }
        if case let DatabaseError.connectionQueryError(reason: reason) = error {
            return reason ?? "Database query failed"
        }
        return error.localizedDescription
    }
}
