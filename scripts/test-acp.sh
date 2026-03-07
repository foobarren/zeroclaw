#!/bin/bash
# Test opencode acp with detailed logging
# Usage: ./scripts/test-acp.sh [log-level]
# Example: ./scripts/test-acp.sh DEBUG

set -e

LOG_LEVEL=${1:-INFO}
WORKDIR="${2:-$(pwd)}"

echo "========================================"
echo "OpenCode ACP Test"
echo "========================================"
echo "Log Level: $LOG_LEVEL"
echo "Working Dir: $WORKDIR"
echo "========================================"
echo ""

# Create temp files for logs
STDOUT_LOG=$(mktemp)
STDERR_LOG=$(mktemp)
trap "rm -f $STDOUT_LOG $STDERR_LOG" EXIT

echo "Starting opencode acp..."
echo "Logs will be saved to:"
echo "  STDOUT: $STDOUT_LOG"
echo "  STDERR: $STDERR_LOG"
echo ""

# Start opencode acp with logging
(
    # Send initialize request
    cat << 'JSON'
{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":1,"clientCapabilities":{"fs":{"readTextFile":false,"writeTextFile":false},"terminal":false},"clientInfo":{"name":"test-client","title":"Test Client","version":"1.0.0"}}}
JSON
    
    # Wait for response
    sleep 2
    
    # Send session/new request
    cat << JSON
{"jsonrpc":"2.0","id":1,"method":"session/new","params":{"cwd":"$WORKDIR","mcpServers":[]}}
JSON
    
    # Wait for session creation
    sleep 2
    
    # Note: Skipping session/prompt as it requires parsing sessionId from response
    # For full prompt testing, use manual testing approach
    sleep 1
) | opencode acp --print-logs --log-level "$LOG_LEVEL" > "$STDOUT_LOG" 2> "$STDERR_LOG" &

ACP_PID=$!
echo "OpenCode PID: $ACP_PID"
echo ""

# Wait for process to complete
wait $ACP_PID 2>/dev/null || true
EXIT_CODE=$?

echo ""
echo "========================================"
echo "Test Results"
echo "========================================"
echo "Exit Code: $EXIT_CODE"
echo ""

# Check for key messages
echo "Checking ACP communication..."
if grep -q '"protocolVersion"' "$STDOUT_LOG"; then
    echo "✅ Initialize successful"
else
    echo "❌ Initialize failed"
fi

if grep -q '"sessionId"' "$STDOUT_LOG"; then
    echo "✅ Session created"
else
    echo "❌ Session creation failed"
fi

if grep -qi "error\|Error\|ERROR" "$STDOUT_LOG" | grep -v "error=" > /dev/null 2>&1; then
    echo "⚠️  Errors detected (see logs)"
fi

echo ""
echo "========================================"
echo "Logs"
echo "========================================"
echo ""
echo "=== STDOUT (last 50 lines) ==="
tail -50 "$STDOUT_LOG"

echo ""
echo "=== STDERR (last 50 lines) ==="
tail -50 "$STDERR_LOG"

echo ""
echo "========================================"
echo "Full logs saved to:"
echo "  $STDOUT_LOG"
echo "  $STDERR_LOG"
echo "========================================"

exit $EXIT_CODE
