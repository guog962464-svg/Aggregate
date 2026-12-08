// Host-only fixture. stdin/stdout carry MCP and stderr carries diagnostics.
const lines = require('node:readline').createInterface({ input: process.stdin });
lines.on('line', line => {
  const { id, method, params } = JSON.parse(line);
  if (id === undefined) return;
  let result;
  switch (method) {
    case 'initialize':
      result = { protocolVersion: '2025-11-25', capabilities: { tools: {} },
        serverInfo: { name: 'echo-fixture', version: '1.0.0' } };
      break;
    case 'tools/list':
      if (process.argv[2] === 'reject-list') return reply({error: {code: -32603, message: 'listing failed'}});
      result = { tools: [{ name: 'echo', inputSchema: { type: 'object' } }] };
      break;
    case 'tools/call':
      if (process.argv[2] === 'silent') return;
      if (process.argv[2] === 'drop') return process.exit(7);
      console.error('fixture handled call');
      result = { content: [{ type: 'text', text: params.arguments.text }] };
      break;
    default:
      return reply({error: { code: -32601, message: 'unknown method' }});
  }
  reply({result});
  function reply(payload) {
    process.stdout.write(JSON.stringify({ jsonrpc: '2.0', id, ...payload }) + '\n');
  }
});
