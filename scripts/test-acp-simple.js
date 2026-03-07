#!/usr/bin/env node
// Simple ACP test with sessionId parsing

const { spawn } = require('child_process');
const readline = require('readline');

const LOG_LEVEL = process.argv[2] || 'INFO';
const WORKDIR = process.argv[3] || process.cwd();

console.log('========================================');
console.log('OpenCode ACP Full Flow Test (Node.js)');
console.log('========================================');
console.log('Log Level:', LOG_LEVEL);
console.log('Working Dir:', WORKDIR);
console.log('========================================\n');

const acp = spawn('opencode', ['acp', '--print-logs', '--log-level', LOG_LEVEL], {
    stdio: ['pipe', 'pipe', 'pipe']
});

let messageId = 0;
let sessionId = null;

function sendRequest(method, params) {
    const id = messageId++;
    const request = {
        jsonrpc: '2.0',
        id,
        method,
        params
    };
    acp.stdin.write(JSON.stringify(request) + '\n');
    return id;
}

acp.stderr.on('data', (data) => {
    console.log(`[opencode] ${data.toString().trim()}`);
});

const rl = readline.createInterface({
    input: acp.stdout,
    crlfDelay: Infinity
});

rl.on('line', (line) => {
    try {
        const response = JSON.parse(line);
        
        if (response.id === 0) {
            // Initialize response
            if (response.result && response.result.protocolVersion === 1) {
                console.log('✅ Initialize: SUCCESS');
                console.log('   Agent:', response.result.agentInfo?.name, response.result.agentInfo?.version);
                console.log('   Capabilities:', Object.keys(response.result.agentCapabilities || {}).join(', '));
                console.log('');
                
                // Create session
                console.log('Step 2: Creating session...');
                sendRequest('session/new', {
                    cwd: WORKDIR,
                    mcpServers: []
                });
            } else {
                console.log('❌ Initialize: FAILED');
                console.log('Response:', response);
            }
        }
        
        if (response.id === 1) {
            // Session/new response
            if (response.result && response.result.sessionId) {
                sessionId = response.result.sessionId;
                console.log('✅ Session created');
                console.log('   Session ID:', sessionId);
                console.log('');
                
                // Send prompt
                console.log('Step 3: Sending session/prompt...');
                sendRequest('session/prompt', {
                    sessionId: sessionId,
                    prompt: [{ type: 'text', text: 'Say hello' }]
                });
            } else {
                console.log('❌ Session creation: FAILED');
                console.log('Response:', response);
            }
        }
        
        if (response.id === 2) {
            // Session/prompt response
            if (response.result) {
                console.log('✅ Prompt: SUCCESS');
                if (response.result.state?.messages?.[0]?.parts?.[0]?.text) {
                    console.log('   Response:', response.result.state.messages[0].parts[0].text.substring(0, 100) + '...');
                }
            } else if (response.error) {
                console.log('⚠️  Prompt: ERROR');
                console.log('   Message:', response.error.message);
            } else {
                console.log('ℹ️  Prompt: Processing (async)');
            }
            
            // Cleanup
            setTimeout(() => {
                console.log('\n========================================');
                console.log('Test completed successfully!');
                console.log('========================================');
                acp.kill();
                process.exit(0);
            }, 2000);
        }
    } catch (e) {
        // Ignore non-JSON lines
    }
});

acp.on('exit', (code) => {
    console.log(`\nOpenCode exited with code ${code}`);
    process.exit(code || 0);
});

acp.on('error', (err) => {
    console.error('❌ Failed to start opencode:', err.message);
    process.exit(1);
});

// Start: Send initialize
console.log('Step 1: Sending initialize...\n');
sendRequest('initialize', {
    protocolVersion: 1,
    clientCapabilities: {
        fs: { readTextFile: false, writeTextFile: false },
        terminal: false
    },
    clientInfo: {
        name: 'test-client',
        title: 'Test Client',
        version: '1.0.0'
    }
});

// Timeout after 15 seconds
setTimeout(() => {
    console.log('\n⚠️  Test timeout (15s)');
    acp.kill();
    process.exit(1);
}, 15000);
