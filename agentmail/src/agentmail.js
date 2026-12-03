// Shared AgentMail setup for the guest-signup agent.
// The API key is read from AGENTMAIL_API_KEY in the environment (root .env for local runs).

import { existsSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { AgentMailClient } from "agentmail";

const rootEnvFile = fileURLToPath(new URL("../../.env", import.meta.url));

// Node >= 20.12 can load .env itself; a missing file just means "use the real environment".
if (typeof process.loadEnvFile === "function" && existsSync(rootEnvFile)) {
  process.loadEnvFile(rootEnvFile);
}

const DEFAULT_INBOX_USERNAME = "damotechy-guest";
const INBOX_CLIENT_ID = "damotechy-guest-inbox-v1";

export function createAgentMailClient() {
  const apiKey = (process.env.AGENTMAIL_API_KEY ?? "").trim();
  if (!apiKey) {
    throw new Error(
      "AGENTMAIL_API_KEY is not set. Copy .env.example to .env and paste your key from https://console.agentmail.to.",
    );
  }
  return new AgentMailClient({ apiKey });
}

// Find-or-create the one inbox this project uses. Creating with a stable
// clientId is safe to retry on every run; if the address already belongs to an
// older inbox we reuse that one instead of failing.
export async function ensureInbox(client) {
  const username = (process.env.AGENTMAIL_INBOX_USERNAME ?? "").trim() || DEFAULT_INBOX_USERNAME;
  const displayName = "Damotechy Guest List";

  try {
    return await client.inboxes.create({ username, displayName, clientId: INBOX_CLIENT_ID });
  } catch (error) {
    const { inboxes } = await client.inboxes.list({ limit: 100 });
    const match =
      inboxes.find((inbox) => inbox.clientId === INBOX_CLIENT_ID) ??
      inboxes.find((inbox) => inbox.email.toLowerCase().startsWith(`${username.toLowerCase()}@`));
    if (match) return match;
    throw error;
  }
}