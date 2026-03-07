# ACP Notification 处理修复 - 完成

## 修复日期
2026-03-08

## 问题描述
ACP stdio 模式通过 `session/update` notification 推送实时内容，但 ZeroClaw 无法正确解析和显示。

## 解决方案

### 1. JSON 字段命名修复
为所有 ACP 结构体添加 serde rename 属性：

```rust
#[derive(Debug, Clone, Serialize)]
struct InitializeParams {
    #[serde(rename = "protocolVersion")]
    protocol_version: u64,
    #[serde(rename = "clientCapabilities")]
    client_capabilities: ClientCapabilities,
    #[serde(rename = "clientInfo")]
    client_info: ClientInfo,
}

#[derive(Debug, Clone, Serialize)]
struct SessionNewParams {
    #[serde(rename = "mcpServers")]
    mcp_servers: Vec<Value>,
}

#[derive(Debug, Clone, Serialize)]
struct SessionPromptParams {
    #[serde(rename = "sessionId")]
    session_id: String,
}
```

### 2. 新增 handle_session_update 方法

实现完整的 ACP SessionUpdate 类型处理：

```rust
fn handle_session_update(update: &Value) {
    let update_type = update.get("sessionUpdate").and_then(|v| v.as_str()).unwrap_or("unknown");
    
    match update_type {
        // 内容流
        "agent_message_chunk" => eprintln!("{}", text),
        "agent_thought_chunk" => eprintln!("💭 {}", text),
        
        // 工具调用
        "tool_call" => eprintln!("🔧 Calling tool: {}", name),
        "tool_call_update" => match status {
            "success" => eprintln!("✅ Completed"),
            "error" => eprintln!("❌ Error: {}", error),
        },
        
        // 执行计划
        "plan" => eprintln!("📋 Plan ({} steps)", steps.len()),
        
        // 其他更新...
    }
}
```

### 3. send_json_rpc_request 循环处理 notification

```rust
loop {
    // 读取每一行
    if let Ok(value) = serde_json::from_str::<Value>(&line) {
        if value.get("id").is_none() {
            // 这是 notification
            if method == "session/update" {
                Self::handle_session_update(update);
            }
            continue; // 继续等待 response
        }
        break; // 这是 response
    }
}
```

### 4. send_prompt 响应解析修复

ACP response 不包含实际内容（内容通过 notification 推送），只返回确认信息：

```rust
let mut response_text = String::from("✅ ACP query completed");
if let Some(usage) = response.get("usage") {
    response_text.push_str(&format!("\n   Tokens: {}", usage["totalTokens"]));
}
if let Some(stop) = response.get("stopReason") {
    response_text.push_str(&format!("\n   Status: {}", stop));
}
```

## 预期用户输出

用户现在将看到实时的 ACP 进度：

```
💭 让我分析一下项目结构...
🔧 Calling tool: read_file
✅ Tool completed
📋 Plan (3 steps)
  根据我的分析，这是一个 Rust 项目...
✅ ACP query completed
   Tokens: 1234
   Status: end_turn
```

## 修改文件

- `src/channels/acp.rs` - ACP 通道实现
  - InitializeParams 等结构体添加 serde rename
  - 新增 handle_session_update 方法
  - 修改 send_json_rpc_request 处理 notification 流
  - 修改 send_prompt 返回确认信息

## 测试验证

```bash
# 测试 ACP notification 显示
RUST_LOG=zeroclaw::channels::acp=debug \
  ./target/debug/zeroclaw agent -m "分析项目" --memory-backend none
```

预期看到：
- debug 日志显示收到的 notification
- eprintln 输出到控制台的实时进度

## 参考资料

- ACP Protocol: https://agentclientprotocol.com/protocol/prompt-turn#3-agent-reports-output
- SessionUpdate Schema: https://github.com/agentclientprotocol/agent-client-protocol/blob/main/schema/schema.json

## 提交记录

```
commit d7b0d245 (0.2.0-dev)
feat(acp): Implement protocol-compliant notification handling
```

---
完成日期：2026-03-08
