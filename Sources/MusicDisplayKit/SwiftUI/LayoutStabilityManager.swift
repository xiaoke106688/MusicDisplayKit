import Foundation
import MusicDisplayKitModel
import MusicDisplayKitLayout
import MusicDisplayKitVexAdapter

#if canImport(SwiftUI)
import SwiftUI

/// Ensures layout and rendering stability by managing caches and invalidation strategies.
public final class LayoutStabilityManager: Sendable {
    /// Cache for laid-out scores keyed by score + layout options.
    private let laidOutScoreCache = NSCache<CacheKey, CachedLaidOutScore>()
    
    /// Cache for render plans keyed by laid-out score revision.
    private let renderPlanCache = NSCache<NSNumber, CachedRenderPlan>()
    
    /// The layout engine used for computations.
    private let layoutEngine: ScoreLayoutEngine
    
    /// The renderer used for render plans.
    private let renderer: ScoreRenderer
    
    public init(
        layoutEngine: ScoreLayoutEngine = MusicLayoutEngine(),
        renderer: ScoreRenderer = VexFoundationRenderer()
    ) {
        self.layoutEngine = layoutEngine
        self.renderer = renderer
        
        // Configure cache limits
        laidOutScoreCache.totalCostLimit = 100 * 1024 * 1024 // 100 MB
        renderPlanCache.totalCostLimit = 50 * 1024 * 1024   // 50 MB
    }
    
    /// Gets or computes a laid-out score with caching.
    func getLaidOutScore(
        _ score: Score,
        options: LayoutOptions
    ) throws -> LaidOutScore {
        let key = CacheKey(score: score, options: options)
        
        if let cached = laidOutScoreCache.object(forKey: key) {
            return cached.laidOutScore
        }
        
        let laidOut = try layoutEngine.layout(score: score, options: options)
        let cached = CachedLaidOutScore(laidOutScore: laidOut)
        laidOutScoreCache.setObject(cached, forKey: key, cost: 1)
        
        return laidOut
    }
    
    /// Gets or computes a render plan with caching.
    func getRenderPlan(
        _ laidOutScore: LaidOutScore,
        target: RenderTarget
    ) throws -> VexRenderPlan {
        let key = NSNumber(value: laidOutScore.renderRevision)
        
        if let cached = renderPlanCache.object(forKey: key) {
            return cached.renderPlan
        }
        
        let plan = try renderer.makeRenderPlan(laidOutScore, target: target)
        let cached = CachedRenderPlan(renderPlan: plan)
        renderPlanCache.setObject(cached, forKey: key, cost: 1)
        
        return plan
    }
    
    /// Clears all caches (useful when memory is tight).
    func clearCaches() {
        laidOutScoreCache.removeAllObjects()
        renderPlanCache.removeAllObjects()
    }
}

// MARK: - Cache Support Classes

private class CachedLaidOutScore {
    let laidOutScore: LaidOutScore
    
    init(laidOutScore: LaidOutScore) {
        self.laidOutScore = laidOutScore
    }
}

private class CachedRenderPlan {
    let renderPlan: VexRenderPlan
    
    init(renderPlan: VexRenderPlan) {
        self.renderPlan = renderPlan
    }
}

private final class CacheKey: NSObject {
    let scoreId: ObjectIdentifier
    let optionsHash: Int
    
    init(score: Score, options: LayoutOptions) {
        self.scoreId = ObjectIdentifier(score)
        self.optionsHash = options.hashValue
    }
    
    override var hash: Int {
        var hasher = Hasher()
        hasher.combine(scoreId.hashValue)
        hasher.combine(optionsHash)
        return hasher.finalize()
    }
    
    override func isEqual(_ object: Any?) -> Bool {
        guard let other = object as? CacheKey else { return false }
        return scoreId == other.scoreId && optionsHash == other.optionsHash
    }
}

// MARK: - Layout Stability Validators

/// Validates that layout output is stable and consistent.
public struct LayoutStabilityValidator {
    /// Verifies that re-laying out the same score produces identical results.
    public static func validateConsistency(
        score: Score,
        options: LayoutOptions,
        layoutEngine: ScoreLayoutEngine
    ) throws -> Bool {
        let layout1 = try layoutEngine.layout(score: score, options: options)
        let layout2 = try layoutEngine.layout(score: score, options: options)
        
        // Compare key metrics
        return layout1.pages.count == layout2.pages.count
            && layout1.renderRevision == layout2.renderRevision
    }
    
    /// Checks for potential layout issues (overflow, clipping, etc.).
    public static func validateLayoutIntegrity(
        laidOutScore: LaidOutScore
    ) -> [LayoutIssue] {
        var issues: [LayoutIssue] = []
        
        for (pageIndex, page) in laidOutScore.pages.enumerated() {
            for (systemIndex, system) in page.systems.enumerated() {
                // Check for horizontal overflow
                if system.width > page.width {
                    issues.append(LayoutIssue(
                        type: .horizontalOverflow,
                        page: pageIndex,
                        system: systemIndex,
                        message: "System width exceeds page width"
                    ))
                }
                
                // Check for vertical overflow
                if system.height > page.maxSystemHeight {
                    issues.append(LayoutIssue(
                        type: .verticalOverflow,
                        page: pageIndex,
                        system: systemIndex,
                        message: "System height exceeds maximum"
                    ))
                }
            }
        }
        
        return issues
    }
}

/// Represents a potential layout issue detected during validation.
public struct LayoutIssue {
    public enum IssueType {
        case horizontalOverflow
        case verticalOverflow
        case misalignment
        case clipping
        case unknown
    }
    
    public let type: IssueType
    public let page: Int
    public let system: Int
    public let message: String
}

// MARK: - Performance Monitoring

/// Monitors and reports layout/render performance metrics.
public struct LayoutPerformanceMonitor: Sendable {
    public struct Metrics: Sendable {
        public let layoutDuration: TimeInterval
        public let renderPlanDuration: TimeInterval
        public let renderExecutionDuration: TimeInterval
        public let totalDuration: TimeInterval
        
        public var averageSystemRenderTime: TimeInterval {
            totalDuration / TimeInterval(totalSystems)
        }
        
        public let totalSystems: Int
        public let totalMeasures: Int
    }
    
    private let startTime = Date()
    private var layoutStart: Date?
    private var layoutDuration: TimeInterval = 0
    private var renderPlanDuration: TimeInterval = 0
    private var renderExecutionDuration: TimeInterval = 0
    
    public mutating func recordLayoutStart() {
        layoutStart = Date()
    }
    
    public mutating func recordLayoutEnd() {
        if let start = layoutStart {
            layoutDuration = Date().timeIntervalSince(start)
        }
    }
    
    public mutating func recordRenderPlanDuration(_ duration: TimeInterval) {
        renderPlanDuration = duration
    }
    
    public mutating func recordRenderExecutionDuration(_ duration: TimeInterval) {
        renderExecutionDuration = duration
    }
    
    public func getMetrics(laidOutScore: LaidOutScore) -> Metrics {
        let totalDuration = Date().timeIntervalSince(startTime)
        let totalSystems = laidOutScore.pages.reduce(0) { $0 + $1.systems.count }
        let totalMeasures = laidOutScore.pages.reduce(0) { pageSum, page in
            pageSum + page.systems.reduce(0) { $0 + $1.measures.count }
        }
        
        return Metrics(
            layoutDuration: layoutDuration,
            renderPlanDuration: renderPlanDuration,
            renderExecutionDuration: renderExecutionDuration,
            totalDuration: totalDuration,
            totalSystems: totalSystems,
            totalMeasures: totalMeasures
        )
    }
}

#endif
