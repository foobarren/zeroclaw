# ACP Notification 行为分析

## 观察到的 Notification 类型

### 1. available_commands_update
```json
{
  "jsonrpc":"2.0",
  "method":"session/update",
  "params":{
    "sessionId":"ses_xxx",
    "update":{
      "sessionUpdate":"available_commands_update",
      "availableCommands":[...]
    }
  }
}
```

**处理状态：** ✅ 已处理（记录 debug 日志）

### 2. Agent 状态更新
实际测试中，ACP **主要通过最终 response 返回内容**，而不是通过 notification 推送消息内容。

## ACP 实际响应格式

### session/prompt 最终响应
```json
{
  "jsonrpc":"2.0",
  "id":2,
  "result":{
    "stopReason":"end_turn",
    "usage":{
      "totalTokens": 1234,
      "inputTokens": 100,
      "outputTokens": 50
    }
  }
}
```

**注意：** ACP 的 response **不包含** `result.state.messages` 或 `result.response` 字段！

## ZeroClaw 当前处理方式

### Notification 处理
1. ✅ 接收 `session/update` notification
2. ✅ 记录 debug 日志
3. ✅ 调用 `handle_session_update` 尝试提取内容
4. ⚠️ 由于 ACP 不推送消息内容，控制台无输出

### Response 处理
1. ✅ 接收最终 response
2. ✅ 返回确认信息："✅ ACP query completed, Tokens: XXX"
3. ⚠️ 无法显示实际内容（因为 ACP 不返回）

## 根本原因

**OpenCode ACP 的工作模式：**
- ACP 是一个**双向通信协议**
- 实际内容通过 **HTTP SSE stream** 推送，而不是通过 stdio
- stdio 模式主要用于**命令和控制**，而不是内容传输

## 解决方案选项

### 方案 A：使用 HTTP 模式（推荐）
配置 ACP 使用 HTTP + SSE 模式，通过 HTTP 端点接收实时内容推送。

**优点：**
- 完整的实时内容推送
- 符合 ACP 设计规范

**缺点：**
- 需要启动 HTTP server
- 架构变更较大

### 方案 B：接受当前行为
接受 stdio 模式下 ACP 只提供确认信息的行为。

**优点：**
- 简单
- 已实现

**缺点：**
- 用户看不到实时进度

### 方案 C：改进确认信息
改进返回给用户的确认信息，包含更多上下文。

**优点：**
- 简单实现
- 用户友好

**实现：**
```rust
let response_text = format!(
    "✅ ACP 查询已提交\n查询内容：{}\nToken 使用：{}",
    query,
    total_tokens
);
```

## 当前状态

- ✅ ACP 连接正常
- ✅ Session 创建正常
- ✅ Query 提交正常
- ⚠️ stdio 模式无实时内容推送（这是 ACP stdio 模式的限制）

## 建议

对于完整的实时内容推送体验，建议：
1. **短期：** 使用方案 C 改进确认信息
2. **长期：** 实现方案 A（HTTP + SSE 模式）

---
分析日期：2026-03-08
