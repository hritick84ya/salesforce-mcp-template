// End-to-end check for the Sales Assistant MCP servers.
//
// 1. Signs in to Salesforce with OAuth 2.0 authorization code + PKCE (no client secret),
//    using the External Client App's consumer key and the http://localhost:8765/callback URL.
// 2. Connects to each hosted MCP server over Streamable HTTP, lists its tools and calls the
//    read tools for real. Write tools are listed but only called with --write.
//
// Usage:
//   SF_LOGIN_URL=https://<my-domain>.my.salesforce.com SF_CLIENT_ID=<consumer key> npm test
//   npm test -- --write     # also logs a call on the first account found
//
// The token is cached in e2e/.token.json (git-ignored) and refreshed when it expires.

import { createServer } from 'node:http';
import { randomBytes, createHash } from 'node:crypto';
import { readFile, writeFile } from 'node:fs/promises';
import { exec } from 'node:child_process';
import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js';

const LOGIN_URL = (process.env.SF_LOGIN_URL || 'https://login.salesforce.com').replace(/\/$/, '');
const CLIENT_ID = process.env.SF_CLIENT_ID;
const PORT = 8765;
const REDIRECT_URI = `http://localhost:${PORT}/callback`;
const MCP_BASE = process.env.SF_MCP_BASE || 'https://api.salesforce.com/platform/mcp/v1/custom';
const READ_URL = process.env.SF_MCP_READ_URL || `${MCP_BASE}/SalesAssistantRead`;
const WRITE_URL = process.env.SF_MCP_WRITE_URL || `${MCP_BASE}/SalesAssistantWrite`;
const TOKEN_FILE = new URL('./.token.json', import.meta.url);
const WRITE = process.argv.includes('--write');

if (!CLIENT_ID) {
  console.error('Set SF_CLIENT_ID to the consumer key of the Sales Assistant MCP external client app.');
  process.exit(1);
}

const b64url = (buf) => buf.toString('base64url');

async function tokenRequest(params) {
  const res = await fetch(`${LOGIN_URL}/services/oauth2/token`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams(params),
  });
  const body = await res.json();
  if (!res.ok) throw new Error(`Token request failed: ${body.error}: ${body.error_description}`);
  return body;
}

function openBrowser(url) {
  const cmd = process.platform === 'darwin' ? 'open' : process.platform === 'win32' ? 'start ""' : 'xdg-open';
  exec(`${cmd} "${url}"`);
}

async function login() {
  const verifier = b64url(randomBytes(32));
  const challenge = b64url(createHash('sha256').update(verifier).digest());
  const state = b64url(randomBytes(16));
  const authorize = new URL(`${LOGIN_URL}/services/oauth2/authorize`);
  authorize.search = new URLSearchParams({
    response_type: 'code',
    client_id: CLIENT_ID,
    redirect_uri: REDIRECT_URI,
    scope: process.env.SF_SCOPE || 'mcp_api refresh_token',
    code_challenge: challenge,
    code_challenge_method: 'S256',
    state,
  });

  const code = await new Promise((resolve, reject) => {
    const server = createServer((req, res) => {
      const url = new URL(req.url, REDIRECT_URI);
      if (url.pathname !== '/callback') {
        res.writeHead(404).end();
        return;
      }
      const error = url.searchParams.get('error');
      const ok = !error && url.searchParams.get('state') === state;
      res.writeHead(200, { 'Content-Type': 'text/plain' })
        .end(ok ? 'Signed in. You can close this tab.' : `Sign-in failed: ${error || 'state mismatch'}`);
      server.close();
      ok ? resolve(url.searchParams.get('code')) : reject(new Error(error || 'state mismatch'));
    });
    server.listen(PORT, () => {
      console.log(`Opening the Salesforce sign-in page. If it does not open, visit:\n${authorize}\n`);
      openBrowser(authorize.toString());
    });
  });

  return tokenRequest({
    grant_type: 'authorization_code',
    code,
    client_id: CLIENT_ID,
    redirect_uri: REDIRECT_URI,
    code_verifier: verifier,
  });
}

async function accessToken({ forceRefresh = false } = {}) {
  let saved = null;
  try {
    saved = JSON.parse(await readFile(TOKEN_FILE, 'utf8'));
  } catch {}
  if (saved && !forceRefresh) return saved.access_token;
  let token;
  if (saved?.refresh_token) {
    try {
      token = await tokenRequest({ grant_type: 'refresh_token', refresh_token: saved.refresh_token, client_id: CLIENT_ID });
      token.refresh_token ??= saved.refresh_token;
    } catch {
      token = null;
    }
  }
  token ??= await login();
  await writeFile(TOKEN_FILE, JSON.stringify(token, null, 2), { mode: 0o600 });
  return token.access_token;
}

async function connect(url, token) {
  const client = new Client({ name: 'salesforce-mcp-template-e2e', version: '1.0.0' });
  const transport = new StreamableHTTPClientTransport(new URL(url), {
    requestInit: { headers: { Authorization: `Bearer ${token}` } },
  });
  await client.connect(transport);
  return client;
}

async function withRetry(fn) {
  try {
    return await fn(await accessToken());
  } catch (e) {
    if (!/401|unauthori[sz]ed|invalid_token/i.test(String(e))) throw e;
    return fn(await accessToken({ forceRefresh: true }));
  }
}

// Salesforce exposes Apex and Flow actions with their REST shape: arguments go in an
// "inputs" array and results come back as action results with "outputValues".
const CALL_TIMEOUT = 150000;
const call = (client, name, args) =>
  client.callTool({ name, arguments: { inputs: [args] } }, undefined, { timeout: CALL_TIMEOUT });
const text = (result) => {
  const raw = (result.content || []).map((c) => c.text ?? JSON.stringify(c)).join('\n');
  try {
    const out = JSON.parse(raw)[0]?.outputValues;
    if (out) return [out.accounts, out.brief, out.summary, out.message, out.taskId].filter(Boolean).join('\n');
  } catch {}
  return raw;
};
let failures = 0;
function check(label, condition, detail = '') {
  console.log(`${condition ? 'PASS' : 'FAIL'}  ${label}${detail ? `\n      ${detail}` : ''}`);
  if (!condition) failures++;
}

await withRetry(async (token) => {
  console.log(`\n== Read server: ${READ_URL}`);
  const read = await connect(READ_URL, token);
  const readTools = (await read.listTools()).tools.map((t) => t.name).sort();
  check('read server lists 3 tools', readTools.join() === 'get_account_brief,get_pipeline_summary,search_accounts', readTools.join());

  const search = await call(read, 'search_accounts', { query: 'lumen' });
  const searchText = text(search);
  const accountId = searchText.match(/001[A-Za-z0-9]{12,15}/)?.[0];
  check('search_accounts finds an account Id', Boolean(accountId), searchText.slice(0, 200));

  if (accountId) {
    const brief = text(await call(read, 'get_account_brief', { accountId }));
    check('get_account_brief returns contacts and opportunities', /Contacts/.test(brief) && /Open opportunities/.test(brief), brief.slice(0, 200));
  }

  const pipeline = text(await call(read, 'get_pipeline_summary', { mineOnly: false }));
  check('get_pipeline_summary returns totals', /Total:/.test(pipeline), pipeline.slice(0, 200));

  const bad = text(await call(read, 'get_account_brief', { accountId: 'nope' }));
  check('bad input returns guidance, not an exception', /search_accounts/.test(bad), bad.slice(0, 200));
  await read.close();

  console.log(`\n== Write server: ${WRITE_URL}`);
  const write = await connect(WRITE_URL, token);
  const writeTools = (await write.listTools()).tools.map((t) => t.name).sort();
  check('write server lists 2 tools', writeTools.join() === 'create_lead,log_call', writeTools.join());
  if (WRITE && accountId) {
    const logged = text(await call(write, 'log_call', { recordId: accountId, subject: 'MCP e2e check', notes: 'Logged by e2e/run.mjs' }));
    check('log_call creates a task', /Call logged/.test(logged), logged.slice(0, 200));
  } else {
    console.log('skip  write tools are not called without --write');
  }
  await write.close();
});

console.log(failures ? `\n${failures} check(s) failed.` : '\nAll checks passed.');
process.exit(failures ? 1 : 0);
