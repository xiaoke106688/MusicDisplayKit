import Foundation
import MusicDisplayKitModel
import MusicDisplayKitLayout
import MusicDisplayKitVexAdapter

#if canImport(SwiftUI)
import SwiftUI
import VexFoundation

/// A high-level SwiftUI view for rendering music scores with proper layout stability.
/// This view handles all caching, layout computation, and rendering in a performant manner.
@available(iOS 17.0, macOS 14.0, *)
public struct MusicScoreView: View {
    /// The view model managing score state and layout.
    @State private var viewModel: ScoreViewModel
    
    /// The layout engine instance.
    private let layoutEngine: ScoreLayoutEngine
    
    /// The render target (e.g., CGImage, SVG).
    private let renderTarget: RenderTarget
    
    /// Cached render plan keyed by render revision.
    @State private var cachedRenderPlan: PreparedScoreRender?
    
    /// Flag to trigger layout computation on initialization or option changes.
    @State private var hasPerformedLayout = false
    
    /// Initializes the score view.
    /// - Parameters:
    ///   - score: The music score to render.
    ///   - layoutOptions: Options controlling layout behavior (spacing, scale, etc.).
    ///   - layoutEngine: The layout engine to use (defaults to MusicLayoutEngine).
    ///   - renderTarget: The render target (defaults to CGImage).
    public init(
        score: Score,
        layoutOptions: LayoutOptions = LayoutOptions(),
        layoutEngine: ScoreLayoutEngine = MusicLayoutEngine(),
        renderTarget: RenderTarget = .cgImage
    ) {
        _viewModel = State(initialValue: ScoreViewModel(score: score, layoutOptions: layoutOptions))
        self.layoutEngine = layoutEngine
        self.renderTarget = renderTarget
    }
    
    public var body: some View {
        Group {
            if let error = viewModel.layoutError {
                ErrorView(error: error)
            } else if viewModel.isLayouting {
                ProgressView("Laying out score...")
            } else if let laidOutScore = viewModel.laidOutScore {
                ScoreCanvasView(
                    laidOutScore: laidOutScore,
                    renderTarget: renderTarget,
                    cachedRenderPlan: cachedRenderPlan,
                    onRenderPlanCached: { plan in
                        cachedRenderPlan = plan
                    }
                )
            } else {
                ProgressView("Initializing...")
            }
        }
        .task {
            if !hasPerformedLayout {
                await viewModel.performLayout(using: layoutEngine)
                hasPerformedLayout = true
            }
        }
        .onChange(of: viewModel.layoutOptions) { _, _ in
            Task {
                await viewModel.performLayout(using: layoutEngine)
            }
        }
    }
}

/// Renders a laid-out score using VexCanvas with proper caching.
@available(iOS 17.0, macOS 14.0, *)
private struct ScoreCanvasView: View {
    let laidOutScore: LaidOutScore
    let renderTarget: RenderTarget
    var cachedRenderPlan: PreparedScoreRender?
    var onRenderPlanCached: (PreparedScoreRender) -> Void
    
    @State private var renderPlan: VexRenderPlan?
    @State private var canvasSize: CGSize = .zero
    @State private var isRendering = false
    
    var body: some View {
        VStack(spacing: 0) {
            Canvas { context in
                if let renderPlan = renderPlan {
                    renderScore(context: context, renderPlan: renderPlan)
                }
            }
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity
            )
            .background(Color(UIColor.systemBackground))
            .onContinuousHover { phase in
                if case .active = phase {
                    // Hover handling can be added here for interactive features
                }
            }
        }
        .task {
            // Check if we need to compute render plan
            if cachedRenderPlan?.renderRevision == laidOutScore.renderRevision {
                // Use cached plan
                renderPlan = cachedRenderPlan?.renderPlan
            } else {
                // Compute new render plan
                await computeRenderPlan()
            }
        }
    }
    
    private func computeRenderPlan() async {
        await MainActor.run {
            isRendering = true
        }
        
        do {
            let renderer = VexFoundationRenderer()
            let plan = try renderer.makeRenderPlan(laidOutScore, target: renderTarget)
            
            await MainActor.run {
                renderPlan = plan
                let prepared = PreparedScoreRender(
                    renderPlan: plan,
                    renderRevision: laidOutScore.renderRevision
                )
                onRenderPlanCached(prepared)
                isRendering = false
            }
        } catch {
            await MainActor.run {
                isRendering = false
            }
        }
    }
    
    private func renderScore(context: GraphicsContext, renderPlan: VexRenderPlan) {
        let renderer = VexFoundationRenderer()
        do {
            let execution = try renderer.executeRenderPlan(renderPlan)
            
            // Draw the execution onto the canvas context
            if let cgImage = execution.cgImage {
                let rect = CGRect(origin: .zero, size: CGSize(
                    width: cgImage.width,
                    height: cgImage.height
                ))
                context.draw(
                    Image(decorative: cgImage, scale: 1),
                    in: rect
                )
            }
        } catch {
            // Rendering error - will be displayed by parent error handling
        }
    }
}

/// Error view for displaying layout/render errors.
@available(iOS 17.0, macOS 14.0, *)
private struct ErrorView: View {
    let error: Error
    
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 32))
                .foregroundColor(.orange)
            
            Text("Rendering Error")
                .font(.headline)
            
            Text(error.localizedDescription)
                .font(.caption)
                .foregroundColor(.secondary)
                .textSelection(.enabled)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}

#endif
