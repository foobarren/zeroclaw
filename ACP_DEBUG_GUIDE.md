# ACP EPIPE Broken Pipe 调试指南

## 问题现象

```
EPIPE: broken pipe, write
errno: -32, code: "EPIPE"
```

这表明 OpenCode ACP 进程已崩溃退出。

## 临时调试方案（无需修改代码）

### 方案 1：手动运行 opencode acp 查看错误

```bash
# 在 ZeroClaw 运行的相同目录下执行
opencode acp

# 然后手动发送 JSON-RPC 请求测试
{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":1,"clientCapabilities":{"fs":{"readTextFile":false,"writeTextFile":false},"terminal":false},"clientInfo":{"name":"ZeroClaw","title":"ZeroClaw ACP Client","version":"0.2.0"}}}
```

观察 OpenCode 的输出和错误信息。

### 方案 2：启用系统日志

```bash
# 查看系统日志中可能有 OpenCode 崩溃信息
journalctl -xe | grep -i opencode

# macOS 查看崩溃报告
log show --predicate 'process == "opencode"' --last 1h
```

### 方案 3：使用 strace/ltrace 跟踪（Linux）

```bash
# 跟踪 opencode 进程
strace -f -o /tmp/opencode.trace opencode acp
```

### 方案 4：检查 OpenCode 版本和日志

```bash
# 检查 opencode 版本
opencode --version

# 查看 opencode 是否有日志文件
ls -la ~/.opencode/
ls -la ./opencode.log
```

## 可能的根本原因

1. **Node.js 版本不兼容**
   - OpenCode 需要特定版本的 Node.js
   ```bash
   node --version
   # 应该是 v18+ 或 v20+
   ```

2. **内存不足**
   - 检查系统内存
   ```bash
   free -h  # Linux
   vm_stat  # macOS
   ```

3. **ACP 协议版本不匹配**
   - ZeroClaw 发送的 protocolVersion 可能与 OpenCode 期望的不符
   - 检查 OpenCode 文档或源码确认支持的协议版本

4. **工作目录问题**
   - OpenCode 可能在特定目录下无法初始化
   - 尝试在不同目录运行

5. **TypeScript/依赖错误**
   - OpenCode 内部可能有未捕获的 TypeScript 错误
   - 查看 OpenCode 安装包是否有错误日志

## 收集诊断信息

运行 ZeroClaw 时设置详细日志：

```bash
RUST_LOG=debug cargo run -- <your-command> 2>&1 | tee /tmp/zeroclaw.log
```

然后查看：
1. OpenCode 进程 PID
2. 发送的最后一个 JSON-RPC 请求
3. 进程退出码

## 报告问题

收集以下信息后报告给 OpenCode 项目：

```bash
# 系统信息
uname -a
node --version
opencode --version

# 复现步骤
# 1. 运行 ZeroClaw
RUST_BACKTRACE=1 RUST_LOG=debug zeroclaw daemon
# 2. 调用 acp_query
# 3. 观察 EPIPE 错误

# 日志附件
# /tmp/zeroclaw.log
```
