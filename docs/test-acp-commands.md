# Test OpenCode ACP Commands

## Quick Test Commands

### 1. Simple Test (Recommended)
```bash
./dev/acp-test.sh [LOG_LEVEL]
```

**Examples:**
```bash
# Default (DEBUG level)
./dev/acp-test.sh

# INFO level
./dev/acp-test.sh INFO

# WARN level
./dev/acp-test.sh WARN
```

**Output:** Shows ACP initialization logs and saves to `/tmp/opencode-test-*.log`

### 2. Detailed Test with Full Logs
```bash
./scripts/test-acp.sh [LOG_LEVEL] [WORKDIR]
```

**Examples:**
```bash
# Default test
./scripts/test-acp.sh

# With DEBUG logging
./scripts/test-acp.sh DEBUG

# With custom working directory
./scripts/test-acp.sh DEBUG /path/to/project
```

**Output:** 
- Shows test progress
- Validates ACP communication (initialize, session creation)
- Saves logs to temp files
- Displays last 50 lines of STDOUT and STDERR

## Manual Testing

### Basic ACP Communication
```bash
# Test initialize only
echo '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":1,"clientCapabilities":{"fs":{},"terminal":false},"clientInfo":{"name":"test","version":"1.0.0"}}}' | opencode acp --print-logs
```

### Full ACP Flow
```bash
(
    # 1. Initialize
    echo '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":1,"clientCapabilities":{"fs":{"readTextFile":false,"writeTextFile":false},"terminal":false},"clientInfo":{"name":"test","version":"1.0.0"}}}'
    sleep 1
    
    # 2. Create session
    echo "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"session/new\",\"params\":{\"cwd\":\"$(pwd)\",\"mcpServers\":[]}}"
    sleep 2
) | opencode acp --print-logs --log-level DEBUG
```

## Expected Success Output

✅ **Initialize Success:**
```json
{"jsonrpc":"2.0","id":0,"result":{"protocolVersion":1,"agentCapabilities":{...}}}
```

✅ **Session Creation Success:**
```json
{"jsonrpc":"2.0","id":1,"result":{"sessionId":"ses_xxx"}}
```

✅ **Log Messages:**
```
INFO ... service=acp-agent protocolVersion=1 initialize
INFO ... service=acp-session-manager ... creating_session
```

## Common Issues

### ❌ Invalid params Error
```
Error handling request {
  code: -32602,
  message: "Invalid params",
  data: {
    protocolVersion: {
      _errors: [ "Invalid input: expected number, received undefined" ],
    },
  },
}
```
**Cause:** JSON field naming (should be `protocolVersion` not `protocol_version`)
**Fix:** Update serde rename attributes in code

### ❌ EPIPE Broken Pipe
```
EPIPE: broken pipe, write
errno: -32, code: "EPIPE"
```
**Cause:** OpenCode process crashed or exited
**Fix:** Check initialize request format and ensure valid JSON

### ❌ Process Exits Immediately
**Cause:** Missing required fields or invalid workdir
**Fix:** Verify `cwd` is absolute path and all required fields present

## Log Levels

- **DEBUG**: Most verbose, shows all internal operations
- **INFO**: Standard operations (recommended for testing)
- **WARN**: Only warnings and errors
- **ERROR**: Only errors

## Integration with ZeroClaw

To test ZeroClaw ACP integration:

```bash
# Run ZeroClaw agent with ACP enabled
RUST_LOG=zeroclaw::channels::acp=debug \
  ./target/debug/zeroclaw agent -m "Analyze project structure use ACP" --memory-backend none

# Look for:
# INFO zeroclaw::channels::acp: ACP initialized successfully
```

## Related Files

- `src/channels/acp.rs` - ACP channel implementation
- `src/tools/acp_tool.rs` - ACP query tool
- `ACP_FIX_SUMMARY.md` - Detailed fix documentation
