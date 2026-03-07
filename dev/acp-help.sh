#!/bin/bash
# Show ACP testing help

cat << 'HELP'
OpenCode ACP Testing Commands
==============================

Quick Test (Recommended):
  ./dev/acp-test.sh [LOG_LEVEL]
  
  Examples:
    ./dev/acp-test.sh          # Default DEBUG level
    ./dev/acp-test.sh INFO     # INFO level
    ./dev/acp-test.sh WARN     # Warnings only

Detailed Test:
  ./scripts/test-acp.sh [LOG_LEVEL] [WORKDIR]
  
  Examples:
    ./scripts/test-acp.sh
    ./scripts/test-acp.sh DEBUG /path/to/project

Manual Test:
  echo '{"jsonrpc":"2.0","id":0,"method":"initialize",...}' | opencode acp --print-logs

ZeroClaw Integration Test:
  RUST_LOG=zeroclaw::channels::acp=debug \
    ./target/debug/zeroclaw agent -m "test" --memory-backend none

Log Files:
  /tmp/opencode-test-*.log    # Quick test logs
  /tmp/zeroclaw*.log          # ZeroClaw logs (if tee'd)

Documentation:
  docs/test-acp-commands.md   # Complete testing guide
  ACP_FIX_SUMMARY.md          # Fix details

HELP
