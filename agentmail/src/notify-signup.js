// Emails the restaurant when a guest joins the list through join.html.
//
//   npm run notify                                     # sample signup
//   npm run notify -- '{"slug":"corner-table-demo","name":"Ada","phone":"+2348000000001","birthday":"2000-04-09","consent":true,"source":"qr"}'
//
// The payload is the same JSON body join.html POSTs to /api/signup, so the n8n
// workflow can pipe its incoming item straight into this script.

import { createAgentMailClient, ensureInbox } from "./agentmail.js";

const SAMPLE_SIGNUP = {
  slug: "corner-table-demo",
  name: "Ada",
  phone: "+2348000000001",
  birthday: "2000-04-09",
  consent: true,
  consent_text: "I agree to receive offers by text or WhatsApp.",
  source: "qr",
};

function readSignup(argv) {
  if (!argv[0]) return SAMPLE_SIGNUP;
  try {
    return JSON.parse(argv[0]);
  } catch {
    throw new Error('Signup payload must be JSON, e.g. npm run notify -- \'{"slug":"corner-table-demo","name":"Ada","phone":"+2348000000001"}\'');
  }
}

function formatSignup(signup) {
  const name = signup.name ?? "(no name)";
  return [
    `New guest on the list: ${name}`,
    "",
    `Restaurant: ${signup.slug ?? "(unknown)"}`,
    `Mobile: ${signup.phone ?? "(none)"}`,
    `Birthday (month/day): ${signup.birthday ?? "(none)"}`,
    `Source: ${signup.source ?? "(unknown)"}`,
    `Consent: ${signup.consent ? "yes" : "no"}`,
    signup.consent_text ? `Consent text: ${signup.consent_text}` : "",
    signup.submitted_at ? `Submitted at: ${signup.submitted_at}` : "",
    "",
    "Reply to this email and the guest-list agent will answer.",
  ]
    .filter(Boolean)
    .join("\n");
}

async function main() {
  const recipient = (process.env.AGENTMAIL_NOTIFY_EMAIL ?? "").trim();
  if (!recipient) {
    throw new Error("AGENTMAIL_NOTIFY_EMAIL is not set. Add the restaurant owner's address to .env (see .env.example).");
  }

  const signup = readSignup(process.argv.slice(2));
  const client = createAgentMailClient();
  const inbox = await ensureInbox(client);

  const sent = await client.inboxes.messages.send(inbox.inboxId, {
    to: recipient,
    subject: `New guest on the list: ${signup.name ?? "guest"}`,
    text: formatSignup(signup),
  });

  console.log(`Sent from ${inbox.email} to ${recipient} (message ${sent.messageId}).`);
}

main().catch((error) => {
  console.error(`AgentMail send failed: ${error.message ?? error}`);
  process.exitCode = 1;
});