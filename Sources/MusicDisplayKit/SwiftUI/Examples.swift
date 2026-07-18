import SwiftUI
import MusicDisplayKit

#if canImport(SwiftUI)

/// Complete example demonstrating how to use the MusicDisplayKit SwiftUI interface.
@available(iOS 17.0, macOS 14.0, *)
struct MusicScoreViewerExample: View {
    @State private var selectedScore: URL?
    @State private var showingFilePicker = false
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("Music Score Viewer")
                        .font(.title)
                        .fontWeight(.bold)
                    
                    Text("Load and display MusicXML scores with stable rendering")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(Color(.systemBackground))
                
                Divider()
                
                if let scoreURL = selectedScore {
                    MusicScoreEditorView(scoreURL: scoreURL)
                } else {
                    VStack(spacing: 24) {
                        Image(systemName: "music.note")
                            .font(.system(size: 64))
                            .foregroundColor(.gray)
                        
                        VStack(spacing: 8) {
                            Text("No Score Loaded")
                                .font(.headline)
                            
                            Text("Tap below to select a MusicXML file")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Button(action: { showingFilePicker = true }) {
                            Label("Open Score", systemImage: "folder.badge.plus")
                                .font(.system(.body, design: .rounded))
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                                .padding(12)
                                .background(Color.blue)
                                .foregroundColor(.white)
                                .cornerRadius(8)
                        }
                        .padding(.horizontal, 32)
                        
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .navigationTitle("Music Display Kit")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    if selectedScore != nil {
                        Button(action: { selectedScore = nil }) {
                            Image(systemName: "xmark")
                        }
                    }
                }
            }
        }
        .fileImporter(
            isPresented: $showingFilePicker,
            allowedContentTypes: [.xml, .data],
            onCompletion: { result in
                if case .success(let url) = result {
                    selectedScore = url
                }
            }
        )
    }
}

// MARK: - Usage Examples in Code

/// Example 1: Basic score rendering
@available(iOS 17.0, macOS 14.0, *)
struct BasicScoreRenderingExample: View {
    @State private var score: Score?
    
    var body: some View {
        VStack {
            if let score = score {
                MusicScoreView(score: score)
            } else {
                Text("Loading score...")
            }
        }
        .task {
            // Load a score from a file
            let loader = MusicXMLLoader()
            if let url = Bundle.main.url(forResource: "sample", withExtension: "mxl") {
                do {
                    let loadedScore = try loader.loadScore(from: url)
                    score = loadedScore
                } catch {
                    print("Failed to load score: \(error)")
                }
            }
        }
    }
}

/// Example 2: Score rendering with custom layout options
@available(iOS 17.0, macOS 14.0, *)
struct CustomLayoutExample: View {
    @State private var score: Score?
    @State private var layoutOptions = LayoutOptions()
    
    var body: some View {
        VStack(spacing: 0) {
            // Options panel
            ScoreOptionsPanel(layoutOptions: $layoutOptions)
                .frame(height: 250)
            
            Divider()
            
            // Score display
            if let score = score {
                MusicScoreView(
                    score: score,
                    layoutOptions: layoutOptions,
                    renderTarget: .cgImage
                )
            }
        }
        .task {
            let loader = MusicXMLLoader()
            if let url = Bundle.main.url(forResource: "sample", withExtension: "mxl") {
                do {
                    score = try loader.loadScore(from: url)
                } catch {
                    print("Failed to load score: \(error)")
                }
            }
        }
    }
}

/// Example 3: Score rendering with performance monitoring
@available(iOS 17.0, macOS 14.0, *)
struct PerformanceMonitoringExample: View {
    @State private var score: Score?
    @State private var metrics: LayoutPerformanceMonitor.Metrics?
    @State private var stabilityIssues: [LayoutIssue] = []
    
    var body: some View {
        VStack {
            if let metrics = metrics {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Performance Metrics")
                        .font(.headline)
                    
                    HStack {
                        Text("Layout Duration:")
                        Spacer()
                        Text("\(String(format: "%.1f", metrics.layoutDuration * 1000)) ms")
                            .monospacedDigit()
                    }
                    .font(.caption)
                    
                    HStack {
                        Text("Render Plan Duration:")
                        Spacer()
                        Text("\(String(format: "%.1f", metrics.renderPlanDuration * 1000)) ms")
                            .monospacedDigit()
                    }
                    .font(.caption)
                    
                    HStack {
                        Text("Total Time:")
                        Spacer()
                        Text("\(String(format: "%.1f", metrics.totalDuration * 1000)) ms")
                            .monospacedDigit()
                            .fontWeight(.semibold)
                    }
                    .font(.caption)
                }
                .padding(12)
                .background(Color(.systemGray6))
                .cornerRadius(8)
            }
            
            if !stabilityIssues.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Layout Issues")
                        .font(.headline)
                        .foregroundColor(.orange)
                    
                    ForEach(stabilityIssues, id: \.message) { issue in
                        Text(issue.message)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(12)
                .background(Color(.systemOrange).opacity(0.1))
                .cornerRadius(8)
            }
            
            if let score = score {
                MusicScoreView(score: score)
            }
        }
        .padding(16)
    }
}

/// Example 4: Score exporting
@available(iOS 17.0, macOS 14.0, *)
struct ScoreExportingExample: View {
    @State private var score: Score?
    @State private var exportedImage: UIImage?
    @State private var showingExportOptions = false
    
    var body: some View {
        VStack {
            if let image = exportedImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else if let score = score {
                MusicScoreView(score: score)
            }
            
            Button("Export as Image") {
                showingExportOptions = true
            }
            .sheet(isPresented: $showingExportOptions) {
                if let score = score {
                    exportScore(score)
                }
            }
        }
    }
    
    private func exportScore(_ score: Score) {
        let exporter = ScoreExporter()
        do {
            let cgImage = try exporter.exportAsImage(score)
            exportedImage = UIImage(cgImage: cgImage)
        } catch {
            print("Export failed: \(error)")
        }
    }
}

// MARK: - Preview

#Preview {
    MusicScoreViewerExample()
}

#endif
