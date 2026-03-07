# ACP EPIPE Broken Pipe 诊断修复计划

## 问题描述

调用 `acp_query` 时报错：
```
EPIPE: broken pipe, write
  fd: 5,
syscall: "write",
errno: -32,
 code: "EPIPE"
```

这表明 OpenCode ACP 进程已崩溃退出，但 ZeroClaw 仍在尝试写入数据。

## 根本原因分析需求

当前代码问题：
1. ❌ stderr 使用 `inherit()` 直接输出到控制台，无法捕获和记录
2. ❌ 进程崩溃时没有收集退出码和错误信息
3. ❌ 缺少详细的诊断日志帮助定位问题

## 建议的修复方案

### 方案 A：最小改动版（推荐用于快速诊断）

**修改点：**
1. 将 `stderr` 从 `inherit()` 改为 `piped()`
2. 添加后台任务异步读取 stderr 并记录到日志
3. 在 EPIPE 错误时记录进程退出码和最后 stderr 输出

**优点：**
- 改动小，风险低
- 可快速实施
- 保留所有 stderr 输出用于诊断

### 方案 B：完整诊断版

在方案 A 基础上增加：
1. 进程退出时自动重启并记录崩溃信息
2. 增强的健康检查机制
3. 详细的 JSON-RPC 消息日志（debug 级别）

## 实施步骤

### Step 1: 修改 stderr 为捕获模式

```rust
// src/channels/acp.rs:222
// 从:
command.stderr(std::process::Stdio::inherit());
// 改为:
command.stderr(std::process::Stdio::piped());
```

### Step 2: 添加 stderr 读取和日志记录

在 `start_process` 函数中添加 stderr 读取任务，将输出记录到 tracing 日志。

### Step 3: 增强错误诊断

在 EPIPE 错误处理中：
- 收集进程退出码
- 记录最后 stderr 输出
- 记录崩溃前的最后一个 JSON-RPC 请求

## 调试步骤

修复后重新测试 `acp_query`，检查日志输出：

```bash
# 启用详细日志
RUST_LOG=zeroclaw=debug,zeroclaw::channels::acp=debug cargo run -- <command>
```

查看日志中：
1. ✅ OpenCode 进程的 stderr 输出
2. ✅ ACP JSON-RPC 请求和响应
3. ✅ 进程退出码和崩溃信息

## 可能的 OpenCode 崩溃原因

1. **协议版本不匹配**: ACP 协议版本变更导致初始化失败
2. **JSON-RPC 格式错误**: 发送了无效的 JSON-RPC 消息
3. **资源限制**: OpenCode 进程内存不足或被系统杀死
4. **内部错误**: TypeScript/Node.js 运行时错误

## 下一步

实施上述修复后，重新运行 `acp_query` 并收集日志，根据 stderr 输出定位 OpenCode 崩溃的根本原因。
