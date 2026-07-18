# SwiftUI 乐谱渲染接口集成指南

## 快速开始

### 1. 导入模块

```swift
import SwiftUI
import MusicDisplayKit
```

### 2. 最简单的使用

```swift
struct ContentView: View {
    @State private var score: Score?
    
    var body: some View {
        if let score = score {
            MusicScoreView(score: score)
        }
        .task {
            let loader = MusicXMLLoader()
            score = try? loader.loadScore(from: url)
        }
    }
}
```

### 3. 完整的编辑器（推荐）

```swift
struct MusicApp: App {
    var body: some Scene {
        WindowGroup {
            MusicScoreEditorView(scoreURL: Bundle.main.url(forResource: "score", withExtension: "mxl"))
        }
    }
}
```

## 核心特性

✅ **排版稳定性保证**
- 确定性布局算法
- 多层缓存机制
- 自动无效化策略

✅ **高性能渲染**
- 渲染计划缓存
- 按需计算
- CGImage + SVG 支持

✅ **完整的控制面板**
- 缩放控制
- 间距调整
- 页面宽度设置
- 预设样式（紧凑/标准/宽松）

✅ **全面的错误处理**
- 自动错误显示
- 详细的错误信息
- 恢复建议

✅ **性能监控**
- 布局时间追踪
- 渲染时间统计
- 稳定性验证

## 文件结构

```
Sources/MusicDisplayKit/SwiftUI/
├── ScoreViewModel.swift           # 核心状态管理
├── MusicScoreView.swift           # 基础渲染视图
├── MusicScoreEditorView.swift     # 完整编辑器
├── ScoreOptionsPanel.swift        # 控制面板
├── LayoutStabilityManager.swift   # 缓存和稳定性
└── Examples.swift                 # 使用示例
```

## 排版稳定性实现

### 1. 确定性布局
- 相同的输入产生相同的布局结果
- 通过 `renderRevision` 追踪变化

### 2. 多层缓存
```
Score + LayoutOptions
    ↓
[已缓存的 LaidOutScore]
    ↓
LaidOutScore + RenderTarget
    ↓
[已缓存的 VexRenderPlan]
    ↓
Canvas 绘制 (无缓存，每次新建)
```

### 3. 自动无效化
- `layoutOptions` 变化 → 重新布局
- `score` 变化 → 重新布局
- `renderRevision` 增加 → 使用新的渲染计划

### 4. 验证工具
```swift
// 验证布局一致性
let isStable = try LayoutStabilityValidator.validateConsistency(
    score: score,
    options: options,
    layoutEngine: layoutEngine
)

// 检测布局问题
let issues = LayoutStabilityValidator.validateLayoutIntegrity(
    laidOutScore: laidOut
)
```

## 布局选项预设

```swift
var options = LayoutOptions()

// 紧凑布局（移动设备）
options.systemLayout = .compact
// → measureToMeasureSpacing = 15
// → noteToNoteSpacing = 2.5

// 标准布局（默认）
options.systemLayout = .standard
// → measureToMeasureSpacing = 30
// → noteToNoteSpacing = 5.0

// 宽松布局（大屏幕）
options.systemLayout = .spacious
// → measureToMeasureSpacing = 50
// → noteToNoteSpacing = 8.0
```

## 导出功能

```swift
let exporter = ScoreExporter()

// 导出为图像
let cgImage = try exporter.exportAsImage(score)

// 导出为 SVG
let svgString = try exporter.exportAsSVG(score)
```

## 性能监控

```swift
var monitor = LayoutPerformanceMonitor()

monitor.recordLayoutStart()
let laidOut = try layoutEngine.layout(score: score, options: options)
monitor.recordLayoutEnd()

let metrics = monitor.getMetrics(laidOutScore: laidOut)
print("总耗时: \(metrics.totalDuration * 1000)ms")
print("每个系统平均: \(metrics.averageSystemRenderTime * 1000)ms")
```

## API 层级

### 高层 API（推荐新手）
- `MusicScoreEditorView` - 开箱即用的编辑器

### 中层 API（常见用途）
- `MusicScoreView` - 简单渲染
- `ScoreOptionsPanel` - 配置面板
- `MusicXMLLoader` - 加载乐谱
- `ScoreExporter` - 导出功能

### 低层 API（高级定制）
- `ScoreViewModel` - 状态管理
- `LayoutStabilityManager` - 自定义缓存
- `LayoutStabilityValidator` - 验证输出
- `LayoutPerformanceMonitor` - 性能追踪

## 常见问题

**Q: 如何加载本地 MusicXML 文件？**
```swift
let loader = MusicXMLLoader()
let score = try loader.loadScore(from: url)
```

**Q: 如何更改乐谱的显示大小？**
```swift
var options = LayoutOptions()
options.scale = 1.5  // 放大 50%
options.pageWidth = 1000  // 设置页面宽度
```

**Q: 如何确保布局稳定性？**
- 始终使用相同的 LayoutOptions
- 避免在布局过程中修改 Score
- 使用 `renderRevision` 作为缓存键

**Q: 性能瓶颈在哪里？**
- 布局计算（使用 LayoutStabilityManager 缓存）
- 渲染计划生成（自动缓存）
- Canvas 绘制（优化：使用 LazyVStack 显示长乐谱）

## 最佳实践

1. **使用 ViewModel 管理状态**
   ```swift
   @State private var viewModel = ScoreViewModel(score: score)
   ```

2. **缓存渲染计划**
   - 自动完成，无需手动干预

3. **防止布局抖动**
   - 防抖 layoutOptions 更新

4. **监控内存使用**
   - 长会话中定期清空缓存

5. **验证稳定性**
   - 在发货前运行 LayoutStabilityValidator

## 总结

这套接口提供了：
- ✅ **稳定的排版** - 确定性、可验证、有缓存
- ✅ **简洁的 API** - 高层、中层、低层选择
- ✅ **完整的工具** - 加载、配置、导出、监控
- ✅ **生产就绪** - 错误处理、性能优化

立即开始使用 `MusicScoreEditorView`！

