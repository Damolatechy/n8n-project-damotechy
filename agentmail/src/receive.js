// Keeps the guest-list agent listening on its inbox over AgentMail's WebSocket
// stream (authenticated with AGENTMAIL_API_KEY, so no public URL is needed).
//
//   npm run receive
//
// Every message the restaurant sends back is answered in the same thread.

import { createAgentMailClient, ensureInbox } from "./agentmail.js";

function replyText(message) {
  const firstName = (message.from ?? "").split("@")[0];
  const ask = message.extractedText ?? message.text ?? "";
  const quoted = ask.trim().slice(0, 500);

  return [
    `Thanks${firstName ? `, ${firstName}` : ""}. I'm the guest-list agent for the restaurant.`,
    "Your note is in the guest-list inbox, and the team can follow up from here.",
    "",
    quoted ? "What you sent:" : "",
    quoted ? quoted.split("\n").map((line) => `> ${line}`).join("\n") : "",
    "",
    "Reply again any time and this thread reaches the same inbox.",
  ]
    .filter(Boolean)
    .join("\n");
}

async function main() {
  const client = createAgentMailClient();
  const inbox = await ensureInbox(client);

  const socket = await client.websockets.connect();

  socket.on("error", (error) => {
    console.error(`AgentMail socket error: ${error.message ?? error}`);
  });

  socket.on("message", async (event) => {
    if (event.type !== "event" || event.eventType !== "message.received") return;

    const message = event.message;
    try {
      const reply = await client.inboxes.messages.reply(inbox.inboxId, message.messageId, {
        text: replyText(message),
      });
      console.log(`Replied to ${message.from} (${message.subject ?? "no subject"}) -> ${reply.messageId}`);
    } catch (error) {
      console.error(`Could not reply to ${message.messageId}: ${error.message ?? error}`);
    }
  });

  await socket.waitForOpen();
  socket.sendSubscribe({
    type: "subscribe",
    inboxIds: [inbox.inboxId],
    eventTypes: ["message.received"],
  });

  console.log(`Listening on ${inbox.email} for replies. Press Ctrl+C to stop.`);
}

main().catch((error) => {
  console.error(`AgentMail listener failed: ${error.message ?? error}`);
  process.exitCode = 1;
});