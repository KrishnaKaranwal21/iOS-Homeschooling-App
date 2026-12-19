// Learnook "push" Edge Function: turns a database change into Apple push notifications.
// Called only by the database triggers in migration 20261219000011_push.sql, with the shared secret.
// Secrets (Dashboard -> Edge Functions -> Secrets): PUSH_WEBHOOK_SECRET, APNS_KEY_ID, APNS_TEAM_ID,
// APNS_PRIVATE_KEY (the .p8 file's text), APNS_TOPIC (the app's bundle id). SUPABASE_URL and
// SUPABASE_SERVICE_ROLE_KEY are provided by Supabase. Deploy with "Verify JWT" turned off.
import { createClient } from "npm:@supabase/supabase-js@2";
import { importPKCS8, SignJWT } from "npm:jose@5";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

type Change = { table: string; type: "INSERT" | "UPDATE"; record: Record<string, any>; old_record?: Record<string, any> };
type Note = { to: string[]; title: string; body: string; url: string; kind: string; thread?: string };

// Apple's sign-in token lasts up to an hour; reuse it for 50 minutes.
let jwt: { value: string; at: number } | null = null;
async function appleToken(): Promise<string> {
  if (jwt && Date.now() - jwt.at < 50 * 60 * 1000) return jwt.value;
  const key = await importPKCS8(Deno.env.get("APNS_PRIVATE_KEY")!.replace(/\\n/g, "\n"), "ES256");
  const value = await new SignJWT({})
    .setProtectedHeader({ alg: "ES256", kid: Deno.env.get("APNS_KEY_ID")! })
    .setIssuer(Deno.env.get("APNS_TEAM_ID")!)
    .setIssuedAt()
    .sign(key);
  jwt = { value, at: Date.now() };
  return value;
}

async function name(id: string): Promise<string> {
  const { data } = await db.from("profiles").select("display_name").eq("id", id).maybeSingle();
  return (data?.display_name || "A Learnook parent").split(" ")[0];
}

async function blocked(a: string, b: string): Promise<boolean> {
  const { data } = await db.rpc("is_blocked_between", { a, b });
  return data === true;
}

async function connectionsOf(id: string): Promise<string[]> {
  const { data } = await db.from("connections").select("requester_id, addressee_id").eq("status", "accepted")
    .or(`requester_id.eq.${id},addressee_id.eq.${id}`);
  return (data ?? []).map((c) => (c.requester_id === id ? c.addressee_id : c.requester_id));
}

/** Who to tell, and what. Never includes a child's name; message text is shortened. */
async function notesFor(change: Change): Promise<Note[]> {
  const r = change.record;
  switch (change.table) {
    case "chat_messages": {
      const { data: thread } = await db.from("chat_threads").select("title, is_group").eq("id", r.thread_id).single();
      const { data: members } = await db.from("chat_members").select("member_id, is_muted").eq("thread_id", r.thread_id);
      const sender = await name(r.sender_id);
      const to: string[] = [];
      for (const m of members ?? []) {
        if (m.member_id === r.sender_id || m.is_muted) continue;
        if (!thread?.is_group && await blocked(m.member_id, r.sender_id)) continue;
        to.push(m.member_id);
      }
      const text = String(r.body ?? "").slice(0, 180);
      return [{
        to, kind: "message", thread: r.thread_id, url: `learnook://chat/${r.thread_id}`,
        title: thread?.is_group ? (thread.title || "Group chat") : sender,
        body: thread?.is_group ? `${sender}: ${text}` : text,
      }];
    }
    case "connections": {
      if (change.type === "INSERT" && r.status === "pending") {
        return [{ to: [r.addressee_id], kind: "request", url: "learnook://community",
                  title: `${await name(r.requester_id)} wants to connect`, body: r.note || "Tap to see their profile." }];
      }
      if (change.type === "UPDATE" && r.status === "accepted" && change.old_record?.status !== "accepted") {
        return [{ to: [r.requester_id], kind: "accepted", url: "learnook://community",
                  title: `${await name(r.addressee_id)} accepted your request`, body: "You can message each other now." }];
      }
      return [];
    }
    case "event_bookings": {
      const { data: event } = await db.from("events").select("id, title, host_id").eq("id", r.event_id).single();
      if (!event) return [];
      const who = await name(r.parent_id);
      const url = `learnook://event/${event.id}`;
      const friends = (await connectionsOf(r.parent_id)).filter((id) => id !== event.host_id);
      const notes: Note[] = [{ to: friends, kind: "joined", url, title: `${who} joined ${event.title}`,
                               body: "Families you know are going." }];
      if (event.host_id !== r.parent_id) {
        notes.push({ to: [event.host_id], kind: "booking", url, title: `New booking for ${event.title}`,
                     body: `${who} booked ${r.places ?? 1} place${(r.places ?? 1) === 1 ? "" : "s"}.` });
      }
      return notes;
    }
    case "event_questions": {
      const { data: event } = await db.from("events").select("id, title, host_id, host_name").eq("id", r.event_id).single();
      if (!event) return [];
      const url = `learnook://event/${event.id}?questions=1`;
      if (change.type === "INSERT" && event.host_id !== r.asker_id) {
        return [{ to: [event.host_id], kind: "question", url, title: `New question on ${event.title}`,
                  body: String(r.question).slice(0, 180) }];
      }
      if (change.type === "UPDATE" && r.answer && !change.old_record?.answer) {
        return [{ to: [r.asker_id], kind: "answer", url, title: `${(event.host_name || "The host").split(" ")[0]} answered your question`,
                  body: String(r.answer).slice(0, 180) }];
      }
      return [];
    }
  }
  return [];
}

async function send(note: Note) {
  if (note.to.length === 0) return;
  const { data: tokens } = await db.from("device_tokens").select("token, environment").in("parent_id", note.to);
  const auth = await appleToken();
  await Promise.all((tokens ?? []).map(async ({ token, environment }) => {
    const host = environment === "development" ? "api.sandbox.push.apple.com" : "api.push.apple.com";
    const res = await fetch(`https://${host}/3/device/${token}`, {
      method: "POST",
      headers: {
        authorization: `bearer ${auth}`,
        "apns-topic": Deno.env.get("APNS_TOPIC")!,
        "apns-push-type": "alert",
        "apns-priority": "10",
        ...(note.thread ? { "apns-collapse-id": note.thread.slice(0, 64) } : {}),
      },
      body: JSON.stringify({
        aps: { alert: { title: note.title, body: note.body }, sound: "default", "thread-id": note.thread ?? note.kind },
        learnook: 1, kind: note.kind, url: note.url,
      }),
    });
    // A phone that removed the app or a stale token: forget it.
    if (res.status === 410 || (res.status === 400 && (await res.text()).includes("BadDeviceToken"))) {
      await db.from("device_tokens").delete().eq("token", token);
    }
  }));
}

Deno.serve(async (req) => {
  if (req.headers.get("x-push-secret") !== Deno.env.get("PUSH_WEBHOOK_SECRET")) {
    return new Response("Forbidden", { status: 403 });
  }
  try {
    const change = (await req.json()) as Change;
    for (const note of await notesFor(change)) await send(note);
    return new Response("ok");
  } catch (error) {
    console.error(error);
    return new Response("error", { status: 500 });
  }
});
