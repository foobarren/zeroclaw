#!/bin/bash
# Test opencode acp with full flow including session/prompt
# Uses FIFO for bidirectional communication

LOG_LEVEL=${1:-INFO}
WORKDIR="${2:-$(pwd)}"

echo "========================================"
echo "OpenCode ACP Full Flow Test"
echo "========================================"
echo "Log Level: $LOG_LEVEL"
echo "Working Dir: $WORKDIR"
echo "========================================"
echo ""

# Create FIFO
FIFO_IN=$(mktemp -u /tmp/acp_fifo_in.XXXXXX)
FIFO_OUT=$(mktemp -u /tmp/acp_fifo_out.XXXXXX)
mkfifo "$FIFO_IN"
mkfifo "$FIFO_OUT"
trap "rm -f $FIFO_IN $FIFO_OUT" EXIT

# Create temp files for logs
STDOUT_LOG=$(mktemp)
STDERR_LOG=$(mktemp)
trap "rm -f $FIFO_IN $FIFO_OUT $STDOUT_LOG $STDERR_LOG" EXIT

echo "Starting opencode acp with FIFO..."
echo "FIFO: $FIFO_IN"
echo ""

# Start opencode, reading from FIFO
cat "$FIFO_IN" | opencode acp --print-logs --log-level "$LOG_LEVEL" > "$STDOUT_LOG" 2> "$STDERR_LOG" &
ACP_PID=$!

# Wait for startup
sleep 2

# Check if process is running
if ! kill -0 $ACP_PID 2>/dev/null; then
    echo "❌ OpenCode process exited immediately"
    cat "$STDERR_LOG"
    exit 1
fi

echo "✅ OpenCode PID: $ACP_PID"
echo ""

# Function to send JSON and get response
send_json() {
    local json="$1"
    local id="$2"
    
    echo "$json" > "$FIFO_IN"
    sleep 2
    
    # Wait for response in log
    local line=$(grep -E "^\{\"jsonrpc\":\"2\.0\",\"id\":$id" "$STDOUT_LOG" | tail -1)
    echo "$line"
}

# Send initialize
echo "Step 1: Sending initialize..."
INIT_RESP=$(send_json '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":1,"clientCapabilities":{"fs":{"readTextFile":false,"writeTextFile":false},"terminal":false},"clientInfo":{"name":"test-client","title":"Test Client","version":"1.0.0"}}}' 0)

if [ -n "$INIT_RESP" ] && echo "$INIT_RESP" | grep -q '"protocolVersion":1'; then
    echo "✅ Initialize: SUCCESS"
else
    echo "❌ Initialize: FAILED"
    echo "Response: $INIT_RESP"
fi
echo ""

# Send session/new
echo "Step 2: Creating session..."
SESSION_RESP=$(send_json "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"session/new\",\"params\":{\"cwd\":\"$WORKDIR\",\"mcpServers\":[]}}" 1)

if [ -n "$SESSION_RESP" ] && echo "$SESSION_RESP" | grep -q '"sessionId"'; then
    echo "✅ Session created"
    SESSION_ID=$(echo "$SESSION_RESP" | grep -o '"sessionId":"[^"]*"' | cut -d'"' -f4)
    echo "   Session ID: $SESSION_ID"
else
    echo "❌ Session creation: FAILED"
    echo "Response: $SESSION_RESP"
    SESSION_ID=""
fi
echo ""

# Send session/prompt if we have sessionId
if [ -n "$SESSION_ID" ]; then
    echo "Step 3: Sending session/prompt..."
    PROMPT_JSON="{\"jsonrpc\":\"2.0\",\"id\":2,\"method\":\"session/prompt\",\"params\":{\"sessionId\":\"$SESSION_ID\",\"prompt\":[{\"type\":\"text\",\"text\":\"Say hi\"}]}}"
    echo "$PROMPT_JSON" > "$FIFO_IN"
    sleep 3
    
    PROMPT_RESP=$(grep -E "^\{\"jsonrpc\":\"2\.0\",\"id\":2" "$STDOUT_LOG" | tail -1)
    
    if [ -n "$PROMPT_RESP" ]; then
        echo "✅ Prompt response received"
        if echo "$PROMPT_RESP" | grep -q '"result"'; then
            echo "   ✓ Prompt succeeded"
        elif echo "$PROMPT_RESP" | grep -q '"error"'; then
            echo "   ⚠️  Prompt error:"
            echo "$PROMPT_RESP" | grep -o '"message":"[^"]*"' | head -1
        fi
    else
        echo "⚠️  No prompt response yet (may be async)"
    fi
fi
echo ""

# Cleanup
echo "Stopping..."
kill $ACP_PID 2>/dev/null
wait $ACP_PID 2>/dev/null

echo ""
echo "========================================"
echo "Summary"
echo "========================================"
if [ -n "$SESSION_ID" ]; then
    echo "✅ Full ACP flow completed!"
    echo "   Session: $SESSION_ID"
else
    echo "❌ ACP flow failed"
fi

echo ""
echo "Logs:"
echo "  $STDOUT_LOG"
echo "  $STDERR_LOG"
echo "========================================"
