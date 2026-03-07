# ACP 测试命令

## 问题已修复 ✅

之前执行报错 `Invalid params - Session not found: PLACEHOLDER` 是因为测试脚本使用了占位符 sessionId。
现已修复，移除了无效的 session/prompt 测试。

## 可用命令

### 1. 快速测试（推荐）⚡

```bash
./dev/acp-test.sh [LOG_LEVEL]
```

**示例：**
```bash
./dev/acp-test.sh          # DEBUG 级别（默认）
./dev/acp-test.sh INFO     # INFO 级别
./dev/acp-test.sh WARN     # 仅警告
```

**输出：** 直接显示 ACP 日志并保存到 `/tmp/opencode-test-*.log`

---

### 2. 详细测试 📊

```bash
./scripts/test-acp.sh [LOG_LEVEL] [WORKDIR]
```

**示例：**
```bash
./scripts/test-acp.sh                    # INFO 级别，当前目录
./scripts/test-acp.sh DEBUG              # DEBUG 级别
./scripts/test-acp.sh DEBUG /path/to/prj # 指定工作目录
```

**输出：**
- ✅ 测试结果摘要（Initialize/Session 状态）
- ✅ 日志前 50 行
- ✅ 完整日志路径

---

### 3. Shell 函数（最方便）🔧

```bash
source ~/.zshrc
test-acp [LOG_LEVEL]
```

**示例：**
```bash
test-acp        # 快速测试
test-acp DEBUG  # 详细日志
```

---

### 4. 手动测试 📝

```bash
# 仅测试 initialize
echo '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":1,"clientCapabilities":{"fs":{},"terminal":false},"clientInfo":{"name":"test","version":"1.0.0"}}}' | opencode acp --print-logs

# 完整流程（initialize + session/new）
(
    echo '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":1,"clientCapabilities":{"fs":{},"terminal":false},"clientInfo":{"name":"test","version":"1.0.0"}}}'
    sleep 1
    echo "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"session/new\",\"params\":{\"cwd\":\"$(pwd)\",\"mcpServers\":[]}}"
    sleep 2
) | opencode acp --print-logs
```

---

## 预期输出

### ✅ 成功标志

```json
{"jsonrpc":"2.0","id":0,"result":{"protocolVersion":1,"agentCapabilities":{...}}}
```

```
INFO ... service=acp-agent protocolVersion=1 initialize
INFO ... service=acp-session-manager ... creating_session
```

### ❌ 失败标志

```
Error handling request {
  code: -32602,
  message: "Invalid params",
  ...
}
```

```
EPIPE: broken pipe, write
errno: -32
```

---

## 日志文件位置

| 命令 | 日志路径 |
|------|----------|
| `./dev/acp-test.sh` | `/tmp/opencode-test-*.log` |
| `./scripts/test-acp.sh` | `/var/folders/.../tmp.*` |
| `test-acp` (shell 函数) | `/tmp/acp-test-*.log` |

---

## 故障排查

### 问题：Invalid params - protocolVersion undefined

**原因：** JSON 字段命名错误（应该是 `protocolVersion` 不是 `protocol_version`）

**解决：** 已修复在 `src/channels/acp.rs` 中使用 `#[serde(rename = "protocolVersion")]`

### 问题：EPIPE broken pipe

**原因：** ACP 进程崩溃或提前退出

**解决：** 
1. 检查 initialize 请求格式
2. 确保 `cwd` 是绝对路径
3. 使用 `--print-logs` 查看 OpenCode 错误输出

### 问题：Session not found

**原因：** 使用了无效或占位符 sessionId

**解决：** 从 session/new 响应中解析真实 sessionId

---

## 相关文档

- `ACP_FIX_SUMMARY.md` - 详细修复说明
- `docs/test-acp-commands.md` - 完整测试指南
- `AGENTS.md` - 修复过程记录

---

## 最后更新

2026-03-07 - 修复 PLACEHOLDER sessionId 问题

---

## 🔥 完整流程测试（包含 sessionId 解析）

### 使用 Node.js 脚本（推荐用于完整测试）

```bash
./scripts/test-acp-simple.js [LOG_LEVEL] [WORKDIR]
```

**示例：**
```bash
./scripts/test-acp-simple.js        # 默认设置
./scripts/test-acp-simple.js INFO   # INFO 级别日志
```

**输出示例：**
```
✅ Initialize: SUCCESS
   Agent: OpenCode 1.2.10
   Capabilities: loadSession, mcpCapabilities, ...

✅ Session created
   Session ID: ses_336eb7ce7ffeaKRz8H3RJsoz8h

✅ Prompt: SUCCESS
   Response: Hello! How can I help you today?...

✅ Full ACP flow completed!
```

**优势：**
- ✅ 自动解析 sessionId
- ✅ 完整测试 initialize → session/new → session/prompt
- ✅ 实时显示解析结果
- ✅ 自动清理进程

---

### 已解析到的真实 Session ID 示例

在实际测试中，成功解析到的 sessionId 格式：
```
ses_336eb7ce7ffeaKRz8H3RJsoz8h
ses_33713bbf8ffeePYeq1KOzftz15
```

格式：`ses_` + 24 个字符的随机字符串

---
