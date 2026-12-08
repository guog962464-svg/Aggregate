import { McpServer } from '@modelcontextprotocol/server';
import { StdioServerTransport } from '@modelcontextprotocol/server/stdio';
import { registerEchoTool } from './node_modules/@modelcontextprotocol/server-everything/dist/tools/echo.js';
async function main() {
  const server = new McpServer({name:'isolated-everything-echo',version:'2.4.1'});
  registerEchoTool(server);
  await server.connect(new StdioServerTransport());
  if (process.version !== 'v26.14.0') throw Error('unexpected Node version');
  process.stderr.write('fixture-diagnostic');
  process.exitCode = 23;
}
main().catch(error => { console.error(error); process.exitCode = 24; });
