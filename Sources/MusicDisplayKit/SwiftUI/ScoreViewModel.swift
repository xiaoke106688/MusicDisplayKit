import Foundation
import Observation
import MusicDisplayKitModel
import MusicDisplayKitLayout
import MusicDisplayKitVexAdapter

#if canImport(SwiftUI)
import SwiftUI

/// Represents the layout and render state of a score.
@Observable
public final class ScoreViewModel: Sendable {
    /// The original score model.
    public let score: Score
    
    /// Layout options controlling how the score is rendered.
    public var layoutOptions: LayoutOptions
    
    /// The laid-out score (cached after layout computation).
    public private(set) var laidOutScore: LaidOutScore?
    
    /// Whether layout is currently in progress.
    public private(set) var isLayouting: Bool = false
    
    /// Tracks the current render revision for cache invalidation.
    public private(set) var renderRevision: UInt64 = 0
    
    /// Any error encountered during layout.
    public private(set) var layoutError: Error?
    
    /// Initializes the view model with a score and optional layout options.
    public init(score: Score, layoutOptions: LayoutOptions = LayoutOptions()) {
        self.score = score
        self.layoutOptions = layoutOptions
    }
    
    /// Performs layout computation asynchronously.
    /// - Parameter layoutEngine: The layout engine to use.
    public func performLayout(using layoutEngine: ScoreLayoutEngine) async {
        await MainActor.run {
            self.isLayouting = true
            self.layoutError = nil
        }
        
        do {
            let laid = try layoutEngine.layout(score: score, options: layoutOptions)
            
            await MainActor.run {
                self.laidOutScore = laid
                self.renderRevision &+= 1
                self.isLayouting = false
            }
        } catch {
            await MainActor.run {
                self.layoutError = error
                self.isLayouting = false
            }
        }
    }
    
    /// Updates layout options and triggers re-layout.
    /// - Parameter options: New layout options.
    /// - Parameter layoutEngine: The layout engine to use.
    public func updateLayoutOptions(_ options: LayoutOptions, using layoutEngine: ScoreLayoutEngine) async {
        self.layoutOptions = options
        await performLayout(using: layoutEngine)
    }
}

/// Cached render plan for a laid-out score.
public struct PreparedScoreRender: Sendable {
    public let renderPlan: VexRenderPlan
    public let renderRevision: UInt64
    
    public init(renderPlan: VexRenderPlan, renderRevision: UInt64) {
        self.renderPlan = renderPlan
        self.renderRevision = renderRevision
    }
}
#endif
