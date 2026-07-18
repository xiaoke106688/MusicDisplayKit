import Foundation
import MusicDisplayKitModel
import MusicDisplayKitLayout

#if canImport(SwiftUI)
import SwiftUI

/// A configurable panel for adjusting score layout and rendering options.
@available(iOS 17.0, macOS 14.0, *)
public struct ScoreOptionsPanel: View {
    @Binding var layoutOptions: LayoutOptions
    
    public init(layoutOptions: Binding<LayoutOptions>) {
        self._layoutOptions = layoutOptions
    }
    
    public var body: some View {
        Form {
            Section("Scale & Spacing") {
                Slider(
                    value: $layoutOptions.scale,
                    in: 0.5...2.0,
                    step: 0.1,
                    label: { Text("Scale") }
                )
                Text("Scale: \(String(format: "%.1f", layoutOptions.scale))x")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Slider(
                    value: $layoutOptions.pageWidth,
                    in: 400...1200,
                    step: 10,
                    label: { Text("Page Width") }
                )
                Text("Width: \(Int(layoutOptions.pageWidth))pt")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Section("Layout Style") {
                Picker("System Layout", selection: $layoutOptions.systemLayout) {
                    Text("Compact").tag(SystemLayout.compact)
                    Text("Standard").tag(SystemLayout.standard)
                    Text("Spacious").tag(SystemLayout.spacious)
                }
            }
            
            Section("Display Options") {
                Toggle("Show Ledger Lines", isOn: $layoutOptions.showLedgerLines)
                Toggle("Auto-Scale to Width", isOn: $layoutOptions.autoScaleToWidth)
            }
        }
    }
}

/// Layout style enumeration for different score presentations.
public enum SystemLayout: String, CaseIterable {
    case compact = "compact"
    case standard = "standard"
    case spacious = "spacious"
    
    public var description: String {
        switch self {
        case .compact:
            return "Compact spacing"
        case .standard:
            return "Standard spacing"
        case .spacious:
            return "Spacious layout"
        }
    }
}

/// Extended LayoutOptions with additional layout configurations.
extension LayoutOptions {
    /// The selected system layout style.
    public var systemLayout: SystemLayout {
        get {
            // Map spacing values to layout style
            let spacing = measureToMeasureSpacing
            if spacing < 20 {
                return .compact
            } else if spacing > 40 {
                return .spacious
            } else {
                return .standard
            }
        }
        set {
            // Apply layout style-specific spacing
            switch newValue {
            case .compact:
                measureToMeasureSpacing = 15
                noteToNoteSpacing = 2.5
            case .standard:
                measureToMeasureSpacing = 30
                noteToNoteSpacing = 5.0
            case .spacious:
                measureToMeasureSpacing = 50
                noteToNoteSpacing = 8.0
            }
        }
    }
    
    /// Whether to auto-scale the score to fit the available width.
    public var autoScaleToWidth: Bool {
        get { autoScaleScoreToWidth }
        set { autoScaleScoreToWidth = newValue }
    }
    
    /// Whether to display ledger lines for notes outside the staff.
    public var showLedgerLines: Bool {
        get { true } // Default: always show ledger lines
        set { } // Placeholder for future implementation
    }
}

#endif
