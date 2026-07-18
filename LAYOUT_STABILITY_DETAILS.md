# 乐谱排版稳定性实现指南

## 概述

MusicDisplayKit SwiftUI 接口通过多层设计确保乐谱排版的稳定性和一致性。本文档详细说明了这些机制。

## 1. 确定性布局算法

### 核心原则

布局引擎（`ScoreLayoutEngine`）必须满足：
```
对于相同的 (Score, LayoutOptions) 输入，
产生完全相同的 LaidOutScore 输出
```

### 实现保证

- **无浮点不确定性**：所有计算使用确定性的算术
- **无随机元素**：不依赖随机数生成或顺序不确定的集合
- **无时间依赖**：输出不依赖系统时间或运行时长
- **无竞态条件**：使用 `Sendable` 和线程安全的数据结构

### 验证方法

```swift
// 方法 1：两次布局应该产生相同结果
let layout1 = try layoutEngine.layout(score: score, options: options)
let layout2 = try layoutEngine.layout(score: score, options: options)
assert(layout1.renderRevision == layout2.renderRevision)

// 方法 2：使用验证工具
let isConsistent = try LayoutStabilityValidator.validateConsistency(
    score: score,
    options: options,
    layoutEngine: layoutEngine
)
```

## 2. 渲染版本追踪

### renderRevision 令牌

每个 `LaidOutScore` 都有一个 `renderRevision: UInt64`：

```swift
public class LaidOutScore {
    public let renderRevision: UInt64  // 唯一标识这个布局版本
}
```

### 版本管理

```swift
@Observable
public final class ScoreViewModel {
    public private(set) var renderRevision: UInt64 = 0
    
    public func performLayout(using layoutEngine: ScoreLayoutEngine) async {
        let laid = try layoutEngine.layout(score: score, options: layoutOptions)
        self.laidOutScore = laid
        self.renderRevision &+= 1  // 原子递增
    }
}
```

### 缓存键策略

```swift
// 使用 renderRevision 作为缓存键
if cachedRenderPlan?.renderRevision == laidOutScore.renderRevision {
    // 缓存命中 - 使用已缓存的渲染计划
    renderPlan = cachedRenderPlan?.renderPlan
} else {
    // 缓存未命中 - 计算新的渲染计划
    let plan = try renderer.makeRenderPlan(laidOutScore, target: renderTarget)
}
```

## 3. 三层缓存架构

### 第 1 层：ViewModel 缓存

```
ViewState
├─ score (不可变)
├─ layoutOptions (可变)
├─ laidOutScore (缓存的布局结果)
└─ renderRevision (版本令牌)
```

**特性**：
- 触发条件：`layoutOptions` 变化或初始化
- 作用：避免重复布局计算
- 有效期：直到 `layoutOptions` 或 `score` 变化

### 第 2 层：渲染计划缓存

```
RenderPlanCache
├─ Key: renderRevision (来自 LaidOutScore)
└─ Value: VexRenderPlan
```

**特性**：
- 触发条件：新的 `renderRevision` 出现
- 作用：避免重复生成渲染指令
- 有效期：直到 `LaidOutScore` 变化

### 第 3 层：稳定性管理器缓存（可选）

```swift
let manager = LayoutStabilityManager()

// 双层缓存：Score+Options → LaidOutScore
manager.getLaidOutScore(score, options: options)

// 单层缓存：LaidOutScore → VexRenderPlan  
manager.getRenderPlan(laidOutScore, target: .cgImage)
```

**特性**：
- 跨越多个 View 使用
- 手动生命周期管理
- 可选但推荐用于大型应用

### 缓存无效化流程

```
layoutOptions 改变
    ↓
ScoreViewModel.layoutOptions.didSet
    ↓
performLayout()
    ↓
生成新的 LaidOutScore 和新的 renderRevision
    ↓
RenderPlanCache 查询 → 未命中
    ↓
VexRenderPlan 重新计算
    ↓
Canvas 重新绘制（无缓存）
```

## 4. 排版问题检测

### 完整性验证

```swift
func validateLayoutIntegrity(laidOutScore: LaidOutScore) -> [LayoutIssue] {
    var issues: [LayoutIssue] = []
    
    for (pageIndex, page) in laidOutScore.pages.enumerated() {
        for (systemIndex, system) in page.systems.enumerated() {
            // 检查 1：水平溢出
            if system.width > page.width {
                issues.append(LayoutIssue(
                    type: .horizontalOverflow,
                    page: pageIndex,
                    system: systemIndex,
                    message: "System width \(system.width) exceeds page width \(page.width)"
                ))
            }
            
            // 检查 2：垂直溢出
            if system.height > page.maxSystemHeight {
                issues.append(LayoutIssue(
                    type: .verticalOverflow,
                    page: pageIndex,
                    system: systemIndex,
                    message: "System height exceeds max"
                ))
            }
        }
    }
    
    return issues
}
```

### 使用示例

```swift
let laidOut = try layoutEngine.layout(score: score, options: options)
let issues = LayoutStabilityValidator.validateLayoutIntegrity(laidOutScore: laidOut)

if !issues.isEmpty {
    for issue in issues {
        print("⚠️ \(issue.type) on page \(issue.page): \(issue.message)")
    }
}
```

## 5. 性能监控

### 时间追踪

```swift
var monitor = LayoutPerformanceMonitor()

// 记录布局时间
monitor.recordLayoutStart()
let laidOut = try layoutEngine.layout(score: score, options: options)
monitor.recordLayoutEnd()

// 记录渲染时间
monitor.recordRenderPlanDuration(0.050)      // 50ms
monitor.recordRenderExecutionDuration(0.025) // 25ms

// 获取汇总指标
let metrics = monitor.getMetrics(laidOutScore: laidOut)
print("Layout: \(metrics.layoutDuration * 1000)ms")
print("Render Plan: \(metrics.renderPlanDuration * 1000)ms")
print("Total: \(metrics.totalDuration * 1000)ms")
print("Per-System: \(metrics.averageSystemRenderTime * 1000)ms")
```

### 性能基线

基于 MusicDisplayKit 架构的典型性能：

| 操作 | 时间 | 影响 |
|-----|-----|------|
| 小型乐谱布局 | 10-50ms | ✅ 及时 |
| 中型乐谱布局 | 50-200ms | ✅ 可接受 |
| 大型乐谱布局 | 200-500ms | ⚠️ 使用缓存 |
| 渲染计划生成 | 5-50ms | ✅ 缓存 |
| Canvas 绘制 | 10-100ms | ⚠️ 优化必需 |

## 6. 关键设计决策

### 决策 1：为什么不缓存 VexFactoryExecution？

```swift
// ❌ 错误做法：缓存 execution
let cachedExecution = try renderer.executeRenderPlan(plan)
for frame in frames {
    context.draw(cachedExecution)  // 第二次为空！
}

// ✅ 正确做法：每次新建 execution
for frame in frames {
    let execution = try renderer.executeRenderPlan(plan)
    context.draw(execution)
}
```

**原因**：`VexFactoryExecution` 是单次使用的。`Factory.draw()` 会排空工厂队列，导致缓存的 execution 在第二次使用时无法渲染任何内容。

### 决策 2：为什么使用 renderRevision？

```swift
// ❌ 不精确：深度相等检查
if laidOutScore == cachedLaidOutScore {  // 可能慢
    // 使用缓存
}

// ✅ 精确且快速：版本令牌比较
if laidOutScore.renderRevision == cachedRevision {  // O(1)
    // 使用缓存
}
```

**优点**：
- O(1) 比较时间
- 避免深度对象比较
- 清晰的语义

### 决策 3：为什么 ViewModel 使用 @Observable？

```swift
@Observable  // ✅ 精细粒度的变化追踪
public final class ScoreViewModel {
    public var layoutOptions: LayoutOptions
    // layoutOptions 改变 → 自动触发 View 更新
}

// vs

@ObservedObject  // ❌ 粗粒度，需要手动 didSet
public final class ScoreViewModel: ObservableObject {
    @Published var layoutOptions: LayoutOptions
}
```

**优点**：iOS 17+ 中的 @Observable 支持：
- 自动追踪属性访问
- 最小化重新计算
- 不需要显式 @Published

## 7. 生产清单

在发货前检查：

- [ ] 使用 `LayoutStabilityValidator.validateConsistency()` 验证布局
- [ ] 运行 `validateLayoutIntegrity()` 检查溢出问题
- [ ] 在 LayoutPerformanceMonitor 中监控性能基线
- [ ] 对大型乐谱启用 LayoutStabilityManager 缓存
- [ ] 测试常见的 layoutOptions 预设
- [ ] 验证错误处理路径
- [ ] 检查内存使用（长会话）

## 8. 故障排除

### 问题：乐谱布局变化

**诊断**：
```swift
let layout1 = try layoutEngine.layout(score: score, options: options)
let layout2 = try layoutEngine.layout(score: score, options: options)
print("一致性: \(layout1.renderRevision == layout2.renderRevision)")
```

**可能原因**：
1. `layoutOptions` 在布局过程中改变
2. `score` 模型被修改
3. 浮点数舍入误差

**解决方案**：
- 确保 `Score` 是不可变的
- 在布局前锁定 `layoutOptions`
- 使用确定性的算术操作

### 问题：渲染计划缓存未命中

**诊断**：
```swift
print("缓存的 renderRevision: \(cachedRenderPlan?.renderRevision ?? -1)")
print("当前 renderRevision: \(laidOutScore.renderRevision)")
```

**可能原因**：
1. `laidOutScore` 被意外重新计算
2. `renderRevision` 被递增但应该相同

**解决方案**：
- 检查是否不必要地调用 `performLayout()`
- 验证 `layoutOptions` 没有变化

### 问题：Canvas 绘制为空

**诊断**：
```swift
let execution = try renderer.executeRenderPlan(plan)
print("是否有内容: \(execution.isEmpty)")
```

**可能原因**：
1. 缓存的 `VexFactoryExecution` 被重用
2. 渲染计划为空

**解决方案**：
- 每次调用 `executeRenderPlan()` 创建新的 execution
- 验证 `makeRenderPlan()` 成功返回了有效计划

