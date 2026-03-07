# ACP 超时配置

## 问题背景

ACP query 任务（如代码分析、项目结构分析）可能需要较长时间执行。之前的超时设置过短，导致任务在完成前被中断。

## 超时层级

ACP 查询涉及两层超时：

### 1. Channel 层超时（`src/channels/acp.rs`）

```rust
let timeout_duration = std::time::Duration::from_secs(300); // 5 分钟
```

**适用场景**：
- `initialize` - ACP 初始化握手
- `session/new` - 创建新会话
- `session/prompt` - 发送提示并等待响应

**超时行为**：
- 超过 5 分钟无响应 → 返回 `Timeout waiting for ACP response` 错误
- ACP 进程可能仍在运行，但 ZeroClaw 已放弃等待

### 2. Tool 层超时（`src/tools/acp_tool.rs`）

```rust
const ACP_TIMEOUT_SECS: u64 = 600; // 10 分钟
```

**适用场景**：
- 完整的 `acp_query` 工具执行
- 可能涉及多次 channel 操作

**超时行为**：
- 超过 10 分钟 → 返回 `ACP query timed out after 600 seconds` 错误
- channel 资源被释放

## 超时时间线

```
0s    ┌─────────────────────────────────────────┐
      │ ACP Query Started                       │
5s    │ → initialize (通常 < 2s)                │
10s   │ → session/new (通常 < 3s)               │
15s   │ → session/prompt (开始处理)              │
      │   💭 思考中...                          │
      │   🔧 调用工具...                        │
      │   📊 分析中...                          │
60s   │   [之前：可能超时 ⚠️]                    │
      │   [现在：继续执行 ✅]                    │
120s  │   [之前：可能超时 ⚠️]                    │
      │   [现在：继续执行 ✅]                    │
300s  │ → Channel timeout (5 min) ⚠️            │
600s  │ → Tool timeout (10 min) ⚠️              │
      └─────────────────────────────────────────┘
```

## 典型任务执行时间

| 任务类型 | 预计时间 | 超时风险 |
|----------|---------|----------|
| 简单查询（读取文件） | 5-15 秒 | ✅ 低 |
| 代码分析（单文件） | 15-30 秒 | ✅ 低 |
| 项目结构分析 | 30-90 秒 | ✅ 低 |
| 复杂重构建议 | 2-5 分钟 | ⚠️ 中 |
| 多文件代码生成 | 3-8 分钟 | ⚠️ 中高 |
| 大型项目分析 | 5-10 分钟 | ⚠️ 高 |

## 超时配置调整

### 增加超时时间

编辑 `src/channels/acp.rs`:

```rust
// 增加到 10 分钟
let timeout_duration = std::time::Duration::from_secs(600);
```

编辑 `src/tools/acp_tool.rs`:

```rust
// 增加到 15 分钟
const ACP_TIMEOUT_SECS: u64 = 900;
```

### 减少超时时间（不推荐）

仅在测试或资源受限环境中：

```rust
// 减少到 2 分钟
let timeout_duration = std::time::Duration::from_secs(120);

// Tool 层减少到 3 分钟
const ACP_TIMEOUT_SECS: u64 = 180;
```

## 避免超时的最佳实践

### 1. 拆分复杂查询

❌ **不推荐**：
```
分析整个项目的所有代码，包括依赖关系、架构设计、代码质量评估...
```

✅ **推荐**：
```
1. 分析项目目录结构
2. 读取核心配置文件
3. 分析主要模块
4. 评估代码质量
```

### 2. 使用更具体的查询

❌ **太宽泛**：
```
分析这个代码库
```

✅ **更具体**：
```
分析 src/agent/ 目录下的 Rust 代码结构
```

### 3. 监控进度

启用详细日志查看实时进度：

```bash
RUST_LOG=zeroclaw::channels::acp=debug \
  ./target/debug/zeroclaw agent -m "分析项目" --memory-backend none
```

看到以下输出表示任务仍在进行：

```
💭 让我分析一下项目结构...
🔧 Calling tool: read_file
✅ Tool completed
📋 Plan (5 steps)
  正在读取 AGENTS.md...
  正在分析核心模块...
```

## 超时错误处理

### Channel 超时

```
Error: Timeout waiting for ACP response for method: session/prompt
```

**解决方案**：
1. 检查 ACP 进程是否仍在运行
2. 增加 channel timeout
3. 简化查询内容

### Tool 超时

```
ACP query timed out after 600 seconds
```

**解决方案**：
1. 拆分查询为多个小任务
2. 增加 tool timeout
3. 检查是否有死循环或阻塞

## 调试建议

### 1. 使用进度日志

```bash
# 实时查看 ACP 通知
RUST_LOG=zeroclaw::channels::acp=info \
  ./target/debug/zeroclaw agent -m "复杂分析任务" --memory-backend none
```

### 2. 检查 ACP 进程

```bash
# 查看 opencode 进程
ps aux | grep opencode

# 查看进程资源使用
top -p $(pgrep -f "opencode acp")
```

### 3. 查看完整日志

```bash
# 保存完整日志
RUST_LOG=debug \
  ./target/debug/zeroclaw agent -m "分析项目" --memory-backend none \
  2>&1 | tee acp-debug.log
```

## 相关文档

- [ACP session/prompt 响应解析](./ACP_SESSION_PROMPT_RESPONSE.md)
- [ACP Notification 处理](../ACP_NOTIFICATION_FIX_FINAL.md)
- [ACP Protocol](https://agentclientprotocol.com/protocol/prompt-turn)

---
文档更新日期：2026-03-08
