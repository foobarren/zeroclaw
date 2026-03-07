# ACP Protocol Notification 解析修复

## 问题
ACP stdio 模式通过 `session/update` notification 推送实时内容，但 ZeroClaw 没有正确解析。

## ACP 协议定义

根据 ACP 官方 schema，`SessionUpdate` 有以下几种类型：

| sessionUpdate 值 | 描述 | 关键数据 |
|-----------------|------|----------|
| `agent_message_chunk` | 代理回复内容流 | `text: string` |
| `agent_thought_chunk` | 代理思考过程 | `text: string` |
| `user_message_chunk` | 用户消息回声 | `text: string` |
| `tool_call` | 工具调用发起 | `id, name, input` |
| `tool_call_update` | 工具调用状态 | `status, message, error` |
| `plan` | 执行计划 | `id, steps[]` |
| `available_commands_update` | 可用命令变更 | `availableCommands[]` |
| `current_mode_update` | 会话模式变更 | `currentModeId` |
| `config_option_update` | 配置选项变更 | `configOptions[]` |

## 修复内容

### 1. 添加 handle_session_update 方法

```rust
fn handle_session_update(update: &Value) {
    let update_type = update
        .get("sessionUpdate")
        .and_then(|v| v.as_str())
        .unwrap_or("unknown");

    match update_type {
        // 内容流 - 显示思考或回复
        "agent_thought_chunk" => {
            if let Some(text) = update.get("text").and_then(|v| v.as_str()) {
                eprintln!("💭 {}", text);
            }
        }
        "agent_message_chunk" => {
            if let Some(text) = update.get("text").and_then(|v| v.as_str()) {
                eprintln!("{}", text);
            }
        }
        
        // 工具调用
        "tool_call" => eprintln!("🔧 Calling: {}", name),
        "tool_call_update" => match status {
            "success" => eprintln!("✅ Completed"),
            "error" => eprintln!("❌ Error: {}", error),
        },
        
        // 执行计划
        "plan" => eprintln!("📋 Plan ({} steps)", steps.len()),
        
        // 其他更新类型...
    }
}
```

### 2. 在 send_json_rpc_request 中调用

```rust
if method == "session/update" {
    if let Some(update) = params.get("update") {
        Self::handle_session_update(update);
    }
    continue; // 继续等待最终响应
}
```

## 预期效果

用户现在将看到：

```
💭 让我分析一下项目结构...
🔧 Calling tool: read_file
✅ Tool completed
  根据我的分析，这是一个 Rust 项目...
📋 Plan (3 steps)
```

## 相关文件
- `src/channels/acp.rs` - ACP 通道实现
- ACP Protocol: https://agentclientprotocol.com/protocol/prompt-turn

---
修复日期：2026-03-08
