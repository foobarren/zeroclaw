# ACP session/prompt 响应解析

## ACP 协议规范

根据 [ACP Protocol - Prompt Turn](https://agentclientprotocol.com/protocol/prompt-turn#4-check-for-completion)，`session/prompt` 方法返回以下响应结构：

### 响应格式

```json
{
  "jsonrpc": "2.0",
  "id": 2,
  "result": {
    "stopReason": "end_turn" | "max_tokens" | "max_turn_requests" | "refusal" | "cancelled",
    "usage"?: {
      "totalTokens": number,
      "inputTokens": number,
      "outputTokens": number,
      "cachedReadTokens"?: number,
      "cachedWriteTokens"?: number
    },
    "state"?: {
      "currentModeId"?: string,
      "sessionId"?: string,
      ...
    }
  }
}
```

### stopReason 说明

| 值 | 说明 | 图标 |
|---|---|---|
| `end_turn` | 正常完成 | ✅ |
| `max_tokens` | 达到 token 限制 | ⚠️ |
| `max_turn_requests` | 达到轮次限制 | ⚠️ |
| `refusal` | 代理拒绝 | ❌ |
| `cancelled` | 用户取消 | ⏸️ |

### usage 字段

| 字段 | 说明 |
|------|------|
| `totalTokens` | 总 token 使用量 |
| `inputTokens` | 输入 token 数 |
| `outputTokens` | 输出 token 数 |
| `cachedReadTokens` | 从缓存读取的 token（可选） |
| `cachedWriteTokens` | 写入缓存的 token（可选） |

## ZeroClaw 实现

### 解析逻辑

```rust
async fn send_prompt(...) -> Result<String> {
    let response = self.send_json_rpc_request(...).await?;
    
    // 1. 解析 stopReason
    let stop_reason = response.get("stopReason")...;
    
    // 2. 解析 usage 统计
    if let Some(usage) = response.get("usage") {
        // 提取各项 token 数据
    }
    
    // 3. 解析可选 state 信息
    if let Some(state) = response.get("state") {
        // 检查 mode 变化等
    }
    
    // 4. 返回格式化的响应文本
    Ok(response_text)
}
```

### 输出示例

```
✅ ACP query completed
   📊 Tokens: 1234 total, 456 in, 778 out
   🔄 Mode: code
```

或遇到限制时：

```
⚠️ ACP query reached max tokens
   📊 Tokens: 8192 total, 2048 in, 6144 out
```

或被拒绝时：

```
❌ ACP query refused
   📊 Tokens: 100 total, 100 in
```

## 重要说明

### 内容 vs 元数据

根据 ACP 协议设计：

- **实际消息内容** → 通过 `session/update` notification 推送
- **响应元数据** → 通过 `session/prompt` response 返回

这是 ACP stdio 协议的架构设计，内容与元数据分离：

1. **Notification 流** (`method: "session/update"`)
   - `agent_message_chunk` - 代理回复内容
   - `agent_thought_chunk` - 思考过程
   - `tool_call` - 工具调用
   - 等等...

2. **Response** (`session/prompt` 方法返回)
   - `stopReason` - 停止原因
   - `usage` - 使用统计
   - `state` - 状态信息（可选）

### 为什么这样设计？

1. **实时性** - Notification 可以实时推送内容流
2. **分离关注点** - 内容展示与元数据分离
3. **灵活性** - 客户端可以选择显示或不显示元数据
4. **兼容性** - 与 HTTP SSE 模式保持一致

## 测试

```bash
# 启用详细日志测试
RUST_LOG=zeroclaw::channels::acp=debug \
  ./target/debug/zeroclaw agent -m "用 ACP 分析项目" --memory-backend none

# 预期输出格式
# 💭 思考过程...
# 🔧 工具调用...
# ✅ ACP query completed
#    📊 Tokens: XXX total, YYY in, ZZZ out
```

## 参考资料

- [ACP Protocol - Prompt Turn](https://agentclientprotocol.com/protocol/prompt-turn)
- [ACP Schema - PromptResponse](https://github.com/agentclientprotocol/agent-client-protocol/blob/main/schema/schema.json)
- [StopReason Schema](https://agentclientprotocol.com/protocol/prompt-turn#stop-reasons)

---
文档日期：2026-03-08
