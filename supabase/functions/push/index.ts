// Learnook "push" Edge Function: turns a database change into Apple push notifications.
// Only the database triggers in migration 20261219000011_push.sql call it, with a shared secret. Deploy it with
// "Verify JWT" turned off.
// Secrets (Dashboard -> Edge Functions -> Secrets): PUSH_WEBHOOK_SECRET, APNS_KEY_ID, APNS_TEAM_ID,
// APNS_PRIVATE_KEY (the .p8 file's text), APNS_TOPIC (the app's bundle id). Supabase itself provides SUPABASE_URL and
// SUPABASE_SERVICE_ROLE_KEY.
import { createClient } from "npm:@supabase/supabase-js@2";
import { importPKCS8, SignJWT } from "npm:jose@5";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

/** One row of a table, by column name. */
type Row = Record<string, any>;

/** What a trigger sends: the row as it is now and, for an update, as it was before. */
type Change = { table: string; type: "INSERT" | "UPDATE"; record: Row; old_record?: Row };

/** One notification, and the parents who get it. `url` opens the right page in the app. */
type Note = { to: string[]; title: string; body: string; url: string; kind: string; thread?: string };

Deno.serve(async (request) => {
  if (request.headers.get("x-push-secret") !== Deno.env.get("PUSH_WEBHOOK_SECRET")) {
    return new Response("Forbidden", { status: 403 });
  }
  try {
    const change: Change = await request.json();
    for (const note of await notesFor(change)) await send(note);
    return new Response("ok");
  } catch (error) {
    console.error(error);
    return new Response("error", { status: 500 });
  }
});

// ---------------------------------------------------------------------------
// Who to tell, and what. Never includes a child's name; long text is shortened.
// ---------------------------------------------------------------------------

async function notesFor(change: Change): Promise<Note[]> {
  switch (change.table) {
    case "chat_messages": return await messageNotes(change.record);
    case "connections": return await connectionNotes(change);
    case "event_bookings": return await bookingNotes(change.record);
    case "event_questions": return await questionNotes(change);
    default: return [];
  }
}

/** A new message goes to everyone else in the chat who has not muted it. */
async function messageNotes(message: Row): Promise<Note[]> {
  const { data: thread } = await db.from("chat_threads").select("title, is_group").eq("id", message.thread_id).single();
  const { data: members } = await db.from("chat_members").select("member_id, is_muted")
    .eq("thread_id", message.thread_id);
  const isGroup = thread?.is_group;
  const to: string[] = [];
  for (const member of members ?? []) {
    if (member.member_id === message.sender_id || member.is_muted) continue;
    if (!isGroup && await isBlocked(member.member_id, message.sender_id)) continue;
    to.push(member.member_id);
  }
  const sender = await firstName(message.sender_id);
  const text = shortened(message.body);
  return [{
    to, kind: "message", thread: message.thread_id, url: `learnook://chat/${message.thread_id}`,
    title: isGroup ? (thread?.title || "Group chat") : sender,
    body: isGroup ? `${sender}: ${text}` : text,
  }];
}

/** A request goes to the parent who is asked, the yes back to the one who asked. */
async function connectionNotes({ type, record: connection, old_record: before }: Change): Promise<Note[]> {
  const url = "learnook://community";
  if (type === "INSERT" && connection.status === "pending") {
    return [{ to: [connection.addressee_id], kind: "request", url,
              title: `${await firstName(connection.requester_id)} wants to connect`,
              body: connection.note || "Tap to see their profile." }];
  }
  if (type === "UPDATE" && connection.status === "accepted" && before?.status !== "accepted") {
    return [{ to: [connection.requester_id], kind: "accepted", url,
              title: `${await firstName(connection.addressee_id)} accepted your request`,
              body: "You can message each other now." }];
  }
  return [];
}

/** A booking goes to the parent's connections and to the host. */
async function bookingNotes(booking: Row): Promise<Note[]> {
  const { data: event } = await db.from("events").select("id, title, host_id").eq("id", booking.event_id).single();
  if (!event) return [];
  const parent = await firstName(booking.parent_id);
  const url = `learnook://event/${event.id}`;
  const friends = (await connectionsOf(booking.parent_id)).filter((id) => id !== event.host_id);
  const notes: Note[] = [{ to: friends, kind: "joined", url,
                           title: `${parent} joined ${event.title}`, body: "Families you know are going." }];
  if (event.host_id !== booking.parent_id) {
    const places = booking.places ?? 1;
    notes.push({ to: [event.host_id], kind: "booking", url, title: `New booking for ${event.title}`,
                 body: `${parent} booked ${places} place${places === 1 ? "" : "s"}.` });
  }
  return notes;
}

/** A question goes to the host, the answer back to the parent who asked. */
async function questionNotes({ type, record: question, old_record: before }: Change): Promise<Note[]> {
  const { data: event } = await db.from("events").select("id, title, host_id, host_name")
    .eq("id", question.event_id).single();
  if (!event) return [];
  const url = `learnook://event/${event.id}?questions=1`;
  if (type === "INSERT" && event.host_id !== question.asker_id) {
    return [{ to: [event.host_id], kind: "question", url,
              title: `New question on ${event.title}`, body: shortened(question.question) }];
  }
  if (type === "UPDATE" && question.answer && !before?.answer) {
    return [{ to: [question.asker_id], kind: "answer", url,
              title: `${firstWord(event.host_name || "The host")} answered your question`,
              body: shortened(question.answer) }];
  }
  return [];
}

function shortened(text: string | null): string {
  return (text ?? "").slice(0, 180);
}

function firstWord(name: string): string {
  return name.split(" ")[0];
}

async function firstName(parent: string): Promise<string> {
  const { data } = await db.from("profiles").select("display_name").eq("id", parent).maybeSingle();
  return firstWord(data?.display_name || "A Learnook parent");
}

async function isBlocked(a: string, b: string): Promise<boolean> {
  const { data } = await db.rpc("is_blocked_between", { a, b });
  return data === true;
}

async function connectionsOf(parent: string): Promise<string[]> {
  const { data } = await db.from("connections").select("requester_id, addressee_id").eq("status", "accepted")
    .or(`requester_id.eq.${parent},addressee_id.eq.${parent}`);
  return (data ?? []).map((row) => (row.requester_id === parent ? row.addressee_id : row.requester_id));
}

// ---------------------------------------------------------------------------
// Sending through Apple
// ---------------------------------------------------------------------------

/** Sends a note to every phone of every parent in `to`. */
async function send(note: Note) {
  if (note.to.length === 0) return;
  const { data: phones } = await db.from("device_tokens").select("token, environment").in("parent_id", note.to);
  const headers = {
    authorization: `bearer ${await appleToken()}`,
    "apns-topic": Deno.env.get("APNS_TOPIC")!,
    "apns-push-type": "alert",
    "apns-priority": "10",
    // A newer message in the same chat replaces the one still on the phone.
    ...(note.thread ? { "apns-collapse-id": note.thread.slice(0, 64) } : {}),
  };
  const body = JSON.stringify({
    aps: { alert: { title: note.title, body: note.body }, sound: "default", "thread-id": note.thread ?? note.kind },
    learnook: 1, kind: note.kind, url: note.url,
  });
  await Promise.all((phones ?? []).map(async ({ token, environment }) => {
    const host = environment === "development" ? "api.sandbox.push.apple.com" : "api.push.apple.com";
    const response = await fetch(`https://${host}/3/device/${token}`, { method: "POST", headers, body });
    // The app was removed from this phone, or its token is out of date: forget it.
    if (response.status === 410 || (response.status === 400 && (await response.text()).includes("BadDeviceToken"))) {
      await db.from("device_tokens").delete().eq("token", token);
    }
  }));
}

// Apple's sign-in token lasts up to an hour, so it is used again for 50 minutes.
let savedToken: { value: string; madeAt: number } | null = null;

async function appleToken(): Promise<string> {
  if (savedToken && Date.now() - savedToken.madeAt < 50 * 60 * 1000) return savedToken.value;
  // The key may have been pasted with "\n" written out.
  const key = await importPKCS8(Deno.env.get("APNS_PRIVATE_KEY")!.replace(/\\n/g, "\n"), "ES256");
  const value = await new SignJWT({})
    .setProtectedHeader({ alg: "ES256", kid: Deno.env.get("APNS_KEY_ID")! })
    .setIssuer(Deno.env.get("APNS_TEAM_ID")!)
    .setIssuedAt()
    .sign(key);
  savedToken = { value, madeAt: Date.now() };
  return value;
}
