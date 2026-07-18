import Foundation
import MusicDisplayKitModel
import MusicDisplayKitLayout
import MusicDisplayKitMusicXML
import MusicDisplayKitVexAdapter

#if canImport(SwiftUI)
import SwiftUI

/// A complete, ready-to-use SwiftUI score viewer with full controls and layout stability.
@available(iOS 17.0, macOS 14.0, *)
public struct MusicScoreEditorView: View {
    /// The loaded score.
    @State private var score: Score?
    
    /// The view model managing the score display.
    @State private var viewModel: ScoreViewModel?
    
    /// Layout options.
    @State private var layoutOptions = LayoutOptions()
    
    /// Show the options panel.
    @State private var showOptions = false
    
    /// Loading/error state.
    @State private var isLoading = false
    @State private var errorMessage: String?
    
    /// Score file URL.
    private let scoreURL: URL?
    
    /// Initializes the editor with an optional score URL.
    public init(scoreURL: URL? = nil) {
        self.scoreURL = scoreURL
    }
    
    public var body: some View {
        ZStack {
            VStack(spacing: 0) {
                // Toolbar
                HStack {
                    Button(action: { showOptions.toggle() }) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    
                    Spacer()
                    
                    if isLoading {
                        ProgressView()
                            .scaleEffect(0.8, anchor: .center)
                    }
                }
                .padding(12)
                .background(Color(.secondarySystemBackground))
                
                Divider()
                
                // Score display
                if let viewModel = viewModel {
                    MusicScoreView(
                        score: viewModel.score,
                        layoutOptions: layoutOptions,
                        renderTarget: .cgImage
                    )
                } else if isLoading {
                    ProgressView("Loading score...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let error = errorMessage {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.system(size: 32))
                            .foregroundColor(.red)
                        
                        Text("Failed to Load Score")
                            .font(.headline)
                        
                        Text(error)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .textSelection(.enabled)
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "music.note")
                            .font(.system(size: 48))
                            .foregroundColor(.gray)
                        
                        Text("No Score Loaded")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(.systemBackground))
                }
            }
            
            // Options panel (slide-over)
            if showOptions {
                HStack {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Text("Layout Options")
                                .font(.headline)
                            
                            Spacer()
                            
                            Button(action: { showOptions = false }) {
                                Image(systemName: "xmark")
                                    .font(.system(size: 14, weight: .semibold))
                            }
                        }
                        
                        ScoreOptionsPanel(layoutOptions: $layoutOptions)
                        
                        Spacer()
                    }
                    .padding(16)
                    .frame(width: 320)
                    .background(Color(.systemBackground))
                    
                    Spacer()
                }
                .transition(.move(edge: .leading))
            }
        }
        .task {
            if let url = scoreURL {
                await loadScore(from: url)
            }
        }
    }
    
    private func loadScore(from url: URL) async {
        await MainActor.run {
            isLoading = true
            errorMessage = nil
        }
        
        do {
            let data = try Data(contentsOf: url)
            let loader = MusicXMLLoader()
            let score = try loader.loadScore(from: data, fileName: url.lastPathComponent)
            
            await MainActor.run {
                self.score = score
                self.viewModel = ScoreViewModel(score: score, layoutOptions: layoutOptions)
                isLoading = false
            }
        } catch {
            await MainActor.run {
                errorMessage = error.localizedDescription
                isLoading = false
            }
        }
    }
}

/// Utility class for loading MusicXML files.
public final class MusicXMLLoader: @unchecked Sendable {
    private let parser = MusicXMLParser()
    private let loaderOptions = MusicXMLLoaderOptions()
    private let dataFetcher = FoundationMusicXMLDataFetcher()
    
    public init() {}
    
    /// Loads a score from MusicXML data.
    public func loadScore(from data: Data, fileName: String) throws -> Score {
        let sheetReader = MusicSheetReader(
            parser: parser,
            loaderOptions: loaderOptions,
            loaderDataFetcher: dataFetcher
        )
        
        let source: MusicXMLSource
        if fileName.lowercased().hasSuffix(".mxl") {
            source = .data(data, pathExtension: "mxl")
        } else if fileName.lowercased().hasSuffix(".xml") {
            source = .data(data, pathExtension: "xml")
        } else {
            source = .data(data, pathExtension: nil)
        }
        
        return try sheetReader.read(from: source)
    }
    
    /// Loads a score from a file URL.
    public func loadScore(from url: URL) throws -> Score {
        let data = try Data(contentsOf: url)
        return try loadScore(from: data, fileName: url.lastPathComponent)
    }
}

/// Utility for exporting rendered scores.
public struct ScoreExporter {
    private let layoutEngine: ScoreLayoutEngine
    private let renderer: ScoreRenderer
    
    public init(
        layoutEngine: ScoreLayoutEngine = MusicLayoutEngine(),
        renderer: ScoreRenderer = VexFoundationRenderer()
    ) {
        self.layoutEngine = layoutEngine
        self.renderer = renderer
    }
    
    /// Exports a score as an image.
    public func exportAsImage(
        _ score: Score,
        layoutOptions: LayoutOptions = LayoutOptions()
    ) throws -> CGImage {
        let laidOut = try layoutEngine.layout(score: score, options: layoutOptions)
        var cgImage: CGImage?
        
        try renderer.render(laidOut, target: .cgImage { image in
            cgImage = image
        })
        
        guard let image = cgImage else {
            throw NSError(domain: "ScoreExporter", code: -1, userInfo: [
                NSLocalizedDescriptionKey: "Failed to render score as image"
            ])
        }
        
        return image
    }
    
    /// Exports a score as SVG.
    public func exportAsSVG(
        _ score: Score,
        layoutOptions: LayoutOptions = LayoutOptions()
    ) throws -> String {
        let laidOut = try layoutEngine.layout(score: score, options: layoutOptions)
        
        guard let vexRenderer = renderer as? VexFoundationRenderer else {
            throw NSError(domain: "ScoreExporter", code: -1, userInfo: [
                NSLocalizedDescriptionKey: "Renderer does not support SVG export"
            ])
        }
        
        return try vexRenderer.renderSVG(laidOut)
    }
}

#endif
