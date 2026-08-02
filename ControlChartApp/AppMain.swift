import SwiftUI
import ControlChartAppUI
import ControlChartStore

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
            self.errorMessage = error.localizedDescription
        }
    }
}
