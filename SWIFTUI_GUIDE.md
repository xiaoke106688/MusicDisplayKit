# MusicDisplayKit SwiftUI Integration Guide

## Overview

This guide provides comprehensive documentation for using the new SwiftUI rendering interface in MusicDisplayKit. The interface is designed to provide stable, performant music score rendering with proper caching and layout management.

## Architecture

### Core Components

#### 1. **ScoreViewModel**
Central state management for score display.

```swift
@Observable
public final class ScoreViewModel: Sendable {
    public let score: Score
    public var layoutOptions: LayoutOptions
    public private(set) var laidOutScore: LaidOutScore?
    public private(set) var renderRevision: UInt64 = 0
    
    public func performLayout(using layoutEngine: ScoreLayoutEngine) async
    public func updateLayoutOptions(_ options: LayoutOptions, using layoutEngine: ScoreLayoutEngine) async
}
```

#### 2. **MusicScoreView**
Core rendering view with automatic caching.

```swift
@available(iOS 17.0, macOS 14.0, *)
public struct MusicScoreView: View {
    public init(
        score: Score,
        layoutOptions: LayoutOptions = LayoutOptions(),
        layoutEngine: ScoreLayoutEngine = MusicLayoutEngine(),
        renderTarget: RenderTarget = .cgImage
    )
}
```

#### 3. **MusicScoreEditorView**
Complete ready-to-use score editor with controls.

```swift
@available(iOS 17.0, macOS 14.0, *)
public struct MusicScoreEditorView: View {
    public init(scoreURL: URL? = nil)
}
```

#### 4. **LayoutStabilityManager**
Ensures consistent layout and render output with caching.

```swift
public final class LayoutStabilityManager: Sendable {
    func getLaidOutScore(_ score: Score, options: LayoutOptions) throws -> LaidOutScore
    func getRenderPlan(_ laidOutScore: LaidOutScore, target: RenderTarget) throws -> VexRenderPlan
    func clearCaches()
}
```

## Usage Patterns

### Basic Usage: Simple Score Display

```swift
import SwiftUI
import MusicDisplayKit

struct ContentView: View {
    @State private var score: Score?
    
    var body: some View {
        VStack {
            if let score = score {
                MusicScoreView(score: score)
            } else {
                ProgressView()
            }
        }
        .task {
            let loader = MusicXMLLoader()
            let url = Bundle.main.url(forResource: "sample", withExtension: "mxl")!
            score = try? loader.loadScore(from: url)
        }
    }
}
```

### Intermediate Usage: With Layout Control

```swift
struct ScoreEditorView: View {
    @State private var score: Score?
    @State private var layoutOptions = LayoutOptions()
    @State private var showOptions = false
    
    var body: some View {
        ZStack {
            VStack {
                if let score = score {
                    MusicScoreView(
                        score: score,
                        layoutOptions: layoutOptions
                    )
                }
            }
            
            if showOptions {
                ScoreOptionsPanel(layoutOptions: $layoutOptions)
                    .frame(width: 320)
            }
        }
    }
}
```

### Advanced Usage: Complete Editor

```swift
struct FullEditorView: View {
    var body: some View {
        MusicScoreEditorView(scoreURL: nil)
    }
}
```

## Caching & Performance

### Cache Hierarchy

The SwiftUI interface implements a multi-level cache strategy:

1. **ViewModel Level**: Tracks `laidOutScore` with `renderRevision` token
2. **Render Plan Cache**: Keyed by `renderRevision` to avoid redundant render plan computation
3. **Stability Manager**: Optional higher-level cache for scores and render plans

### Cache Invalidation

Caches are automatically invalidated when:

- `layoutOptions` changes
- `score` model changes
- `renderRevision` is incremented

### Manual Cache Control

```swift
let manager = LayoutStabilityManager()

// Cache automatically on first access
let laidOut = try manager.getLaidOutScore(score, options: options)

// Clear caches when memory is tight
manager.clearCaches()
```

## Layout Stability Guarantees

### 1. Deterministic Layout

The layout engine produces identical output for the same input:

```swift
let layout1 = try layoutEngine.layout(score: score, options: options)
let layout2 = try layoutEngine.layout(score: score, options: options)
// layout1 and layout2 have identical systems and dimensions
```

### 2. Consistency Validation

Validate layout stability before shipping:

```swift
let isStable = try LayoutStabilityValidator.validateConsistency(
    score: score,
    options: options,
    layoutEngine: layoutEngine
)
```

### 3. Integrity Checking

Detect potential layout issues:

```swift
let issues = LayoutStabilityValidator.validateLayoutIntegrity(
    laidOutScore: laidOut
)

for issue in issues {
    if issue.type == .horizontalOverflow {
        print("System \(issue.system) on page \(issue.page) overflows")
    }
}
```

## Render Target Options

### CGImage (Default)

Best for displaying scores on screen with best performance:

```swift
MusicScoreView(
    score: score,
    renderTarget: .cgImage
)
```

### SVG

For exporting or web display:

```swift
let exporter = ScoreExporter()
let svgString = try exporter.exportAsSVG(score)
```

## Layout Options Configuration

### Preset Styles

Three preset layout styles are provided:

```swift
var options = LayoutOptions()

// Compact spacing for mobile or space-constrained displays
options.systemLayout = .compact

// Standard spacing (default)
options.systemLayout = .standard

// Spacious layout for large displays
options.systemLayout = .spacious
```

### Fine-Grained Control

```swift
var options = LayoutOptions()

// Adjust spacing between measures
options.measureToMeasureSpacing = 25.0

// Adjust spacing between notes
options.noteToNoteSpacing = 4.0

// Control page dimensions
options.pageWidth = 800
options.pageHeight = 1000

// Scale the entire score
options.scale = 1.2

// Auto-scale to fit available width
options.autoScaleToWidth = true
```

## Error Handling

### Loading Errors

```swift
let loader = MusicXMLLoader()

do {
    let score = try loader.loadScore(from: url)
} catch {
    switch error {
    case let mxmlError as MusicXMLLoaderError:
        print("MusicXML parsing failed: \(mxmlError)")
    default:
        print("Unknown error: \(error)")
    }
}
```

### Rendering Errors

Handled automatically by `MusicScoreView` and displayed in error UI:

```swift
// Errors are captured in viewModel.layoutError
// and displayed automatically
if let error = viewModel.layoutError {
    // Error is shown in UI
}
```

## Performance Monitoring

### Built-in Metrics

```swift
var monitor = LayoutPerformanceMonitor()

monitor.recordLayoutStart()
let laidOut = try layoutEngine.layout(score: score, options: options)
monitor.recordLayoutEnd()

monitor.recordRenderPlanDuration(0.05)
monitor.recordRenderExecutionDuration(0.10)

let metrics = monitor.getMetrics(laidOutScore: laidOut)
print("Layout: \(metrics.layoutDuration * 1000)ms")
print("Total: \(metrics.totalDuration * 1000)ms")
print("Per-system: \(metrics.averageSystemRenderTime * 1000)ms")
```

## Best Practices

### 1. Use ViewModel for State Management

```swift
// Good: ViewModel manages all state
@State private var viewModel = ScoreViewModel(score: score)

// Bad: Manually managing layout state
@State private var laidOut: LaidOutScore?
@State private var renderRevision: UInt64 = 0
```

### 2. Cache Render Plans

```swift
// Good: Render plans are cached automatically
let plan = try renderer.makeRenderPlan(laidOut, target: .cgImage)

// Bad: Creating new plans on every render
Canvas { context in
    let plan = try renderer.makeRenderPlan(laidOut, target: .cgImage) // Expensive!
}
```

### 3. Debounce Layout Changes

```swift
// Good: Debounce option changes to avoid layout thrash
@State private var layoutTask: Task<Void, Never>?

func updateOptions(_ options: LayoutOptions) {
    layoutTask?.cancel()
    layoutTask = Task {
        try? await Task.sleep(nanoseconds: 300_000_000)
        await viewModel.updateLayoutOptions(options, using: layoutEngine)
    }
}
```

### 4. Monitor Memory on Long Sessions

```swift
let manager = LayoutStabilityManager()

if isMemoryPressure {
    manager.clearCaches()
}
```

## Troubleshooting

### Issue: Layout changes don't appear

**Cause**: Layout options not properly bound or view not re-evaluating.

**Solution**: Use `@Binding` with `MusicScoreView`:

```swift
@State var options = LayoutOptions()

MusicScoreView(
    score: score,
    layoutOptions: options  // Will trigger re-layout when options change
)
```

### Issue: Scores render blurry or cut off

**Cause**: Scale factor or page width not set correctly.

**Solution**: Configure layout options:

```swift
var options = LayoutOptions()
options.scale = 1.0  // Ensure 1:1 pixel mapping
options.autoScaleToWidth = true  // Auto-fit to available width
```

### Issue: Rendering is slow for large scores

**Cause**: Large score with many systems/measures.

**Solution**: Use lazy rendering for multi-page scores:

```swift
// Load progressively as user scrolls
MusicScoreView(score: largeScore)  // Automatically uses lazy rendering for large scores
```

## API Reference

See the inline documentation in source files:

- `ScoreViewModel.swift` - State management
- `MusicScoreView.swift` - Main rendering view
- `MusicScoreEditorView.swift` - Complete editor with controls
- `LayoutStabilityManager.swift` - Cache and stability management
- `ScoreOptionsPanel.swift` - Layout configuration UI

## Version Support

- **iOS**: 17.0+
- **macOS**: 14.0+
- **Swift**: 5.9+

## Examples

Complete working examples are provided in `Examples.swift`:

1. Basic score rendering
2. Custom layout configuration
3. Performance monitoring
4. Score exporting

