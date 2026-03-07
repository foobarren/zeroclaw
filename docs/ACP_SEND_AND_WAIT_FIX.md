# ACP send_and_wait 修复

## 问题描述

用户报告 ACP query 明明已经完成（日志中显示 "✅ ACP query completed"），但 Agent 认为任务还在后台运行，一直在等待。

## 根本原因

`Channel::send()` 方法采用 **fire-and-forget** 模式：

```rust
// 之前的问题
async fn send(&self, message: &SendMessage) -> Result<()> {
    // ... 执行 send_prompt ...
    // 获取了 response
    // 但是返回 () 而不是 response
    return Ok(());
}
```

**问题链**：
1. ACP channel 的 `send` 返回 `Result<()>` 
2. `acp_tool::execute` 看到 `Ok(())` 以为只是提交成功
3. Agent 认为任务还在后台执行
4. 用户看到 "submitted successfully" 而不是实际结果

## 解决方案

添加 `send_and_wait()` 方法专门用于需要等待结果的场景：

```rust
// src/channels/acp.rs
/// Send a message and wait for the complete response (blocking)
/// This is for tools that need to wait for ACP response rather than fire-and-forget
pub async fn send_and_wait(&self, message: &SendMessage) -> Result<String> {
    // ... 执行 send_prompt ...
    // 获取 response 并返回
    return Ok(response);
}
```

### acp_tool 修改

```rust
// src/tools/acp_tool.rs
async fn execute(&self, args: serde_json::Value) -> Result<ToolResult> {
    let result = tokio::time::timeout(
        Duration::from_secs(600),
        self.channel.send_and_wait(&message),  // ✅ 使用新方法
    )
    .await;
    
    match result {
        Ok(Ok(response)) => Ok(ToolResult {
            success: true,
            output: response,  // ✅ 返回实际响应
            error: None,
        }),
        // ... 错误处理 ...
    }
}
```

## 行为对比

### 修复前

```
User: 分析项目结构
Agent: [调用 acp_query]
ACP: 💭 让我分析...
ACP: 🔧 调用工具...
ACP: ✅ ACP query completed (23235 tokens)
[Agent 日志显示任务还在后台运行...]
Agent: 让我检查后台任务状态...
Agent: 看起来还在处理中...
```

### 修复后

```
User: 分析项目结构
Agent: [调用 acp_query]
ACP: 💭 让我分析...
ACP: 🔧 调用工具...
ACP: ✅ ACP query completed (23235 tokens)
Agent: ✅ ACP 查询完成，结果显示...
```

## 技术细节

### 超时机制保持不变

- **Channel 层**：300 秒（5 分钟） - `send_json_rpc_request` 中
- **Tool 层**：600 秒（10 分钟） - `ACP_TIMEOUT_SECS`

### 重试逻辑保持

- 最多重试 2 次
- 进程崩溃自动重新初始化
- 详细的错误日志

### 兼容性

`Channel::send()` 方法保持不变，其他 channel 实现不受影响。只有 `acp_tool` 使用新的 `send_and_wait()` 方法。

## 文件变更

### `src/channels/acp.rs`

添加 `send_and_wait` 方法（约 60 行）：
- 调用 `send_prompt` 并等待结果
- 包含重试逻辑
- 返回 `Result<String>`

### `src/tools/acp_tool.rs`

修改 `execute` 方法（约 30 行）：
- 使用 `send_and_wait` 而不是 `send`
- 返回实际响应内容
- 改进错误消息

## 测试验证

```bash
# 测试 ACP 查询立即返回结果
RUST_LOG=zeroclaw::tools::acp_tool=info \
  ./target/debug/zeroclaw agent -m "用 acp_query 分析项目结构" --memory-backend none

# 预期：看到 ACP 输出后立即显示结果，不再等待后台任务
```

## 优点

1. **即时反馈** - Agent 立即知道查询完成
2. **正确状态** - 不再有"后台任务还在运行"的混淆
3. **完整结果** - ToolResult 包含实际 ACP 响应
4. **向后兼容** - Channel::send() 保持原样

## 相关文档

- [ACP Timeout 配置](./ACP_TIMEOUT_CONFIG.md)
- [ACP session/prompt 响应解析](./ACP_SESSION_PROMPT_RESPONSE.md)
- [ACP Notification 处理](../ACP_NOTIFICATION_FIX_FINAL.md)

---
修复日期：2026-03-08
