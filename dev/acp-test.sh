#!/bin/bash
# Quick test: opencode acp with logging
# Usage: ./dev/acp-test.sh [DEBUG|INFO|WARN|ERROR]

LOG_LEVEL=${1:-DEBUG}

echo "Testing opencode acp with log-level=$LOG_LEVEL..."
echo ""

# Send initialize and session/new, capture output
(
    echo '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":1,"clientCapabilities":{"fs":{},"terminal":false},"clientInfo":{"name":"test","version":"1.0.0"}}}'
    sleep 1
    echo "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"session/new\",\"params\":{\"cwd\":\"$(pwd)\",\"mcpServers\":[]}}"
    sleep 2
) | opencode acp --print-logs --log-level "$LOG_LEVEL" 2>&1 | tee /tmp/opencode-test-$(date +%s).log

echo ""
echo "Log saved to: /tmp/opencode-test-*.log"
