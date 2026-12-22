// 푸시 알림 발송 (Supabase Edge Function, 이름: push)
// Supabase 대시보드 > Edge Functions > Deploy a new function > Via Editor 에 이 파일 전체를 붙여넣고,
// 이름을 push 로 해서 배포해요. "Verify JWT"는 꺼도 돼요. 보건 선생님인지는 아래에서 데이터베이스가 확인해요.
//
// 따로 넣을 비밀 키는 없어요. 알림 서명 키는 처음 쓰일 때 만들어서 push_config 테이블에 저장해요.
//  - {action: "key"}                             → {key}   앱이 알림을 켤 때 쓰는 공개 키
//  - {action: "send", date, text, students: []}  → {pushed, appOnly}  보건 선생님만

const URL_ = Deno.env.get("SUPABASE_URL")!;
const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ??
  JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}").default;
// 알림 회사(애플, 구글)가 문제가 있을 때 연락할 주소로 요구하는 값
const CONTACT = "https://mujamsun.github.io/health-diary/";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

type Bytes = Uint8Array<ArrayBuffer>;
type Sub = { user_id: string; endpoint: string; p256dh: string; auth: string };
type Msg = { message_id: string; student_id: string; body: string };

const enc = (s: string) => new TextEncoder().encode(s) as Bytes;
const b64 = (b: ArrayBuffer | Bytes) =>
  btoa(String.fromCharCode(...new Uint8Array(b))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const unb64 = (s: string) =>
  Uint8Array.from(atob(s.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0)) as Bytes;
const concat = (...a: Bytes[]) => {
  const out = new Uint8Array(a.reduce((n, x) => n + x.length, 0));
  let i = 0;
  for (const x of a) {
    out.set(x, i);
    i += x.length;
  }
  return out as Bytes;
};

// ---------------- 데이터베이스 ----------------
class DbError extends Error {
  constructor(message: string, public status: number) {
    super(message);
  }
}

async function db(path: string, headers: Record<string, string>, body?: unknown) {
  const r = await fetch(`${URL_}/rest/v1/${path}`, {
    method: body === undefined ? "GET" : "POST",
    headers: { "content-type": "application/json", ...headers },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await r.text();
  if (!r.ok) {
    let msg = text;
    try {
      msg = JSON.parse(text).message ?? text;
    } catch { /* JSON 이 아니면 그대로 */ }
    throw new DbError(msg, r.status);
  }
  return text ? JSON.parse(text) : null;
}

const service = () => ({ apikey: SERVICE, authorization: `Bearer ${SERVICE}` });

// ---------------- 서명 키 ----------------
type Keys = { public_key: string; private_jwk: JsonWebKey };
let cached: Keys | undefined;

async function keys(): Promise<Keys> {
  if (cached) return cached;
  const read = async () => (await db("push_config?select=public_key,private_jwk", service()))[0] as Keys | undefined;
  let k = await read();
  if (!k) {
    const pair = await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
    await db("push_config", { ...service(), prefer: "resolution=ignore-duplicates" }, {
      public_key: b64(await crypto.subtle.exportKey("raw", pair.publicKey)),
      private_jwk: await crypto.subtle.exportKey("jwk", pair.privateKey),
    });
    k = await read(); // 동시에 만들었다면 먼저 저장된 키를 씀
  }
  return cached = k!;
}

// ---------------- 웹 푸시 (RFC 8291 암호화, RFC 8292 서명) ----------------
async function hkdf(salt: Bytes, ikm: Bytes, info: Bytes, length: number) {
  const k = await crypto.subtle.importKey("raw", ikm, "HKDF", false, ["deriveBits"]);
  return new Uint8Array(
    await crypto.subtle.deriveBits({ name: "HKDF", hash: "SHA-256", salt, info }, k, length * 8),
  ) as Bytes;
}

async function encrypt(sub: Sub, payload: Bytes) {
  const uaPub = unb64(sub.p256dh);
  const pair = await crypto.subtle.generateKey({ name: "ECDH", namedCurve: "P-256" }, true, ["deriveBits"]);
  const asPub = new Uint8Array(await crypto.subtle.exportKey("raw", pair.publicKey)) as Bytes;
  const uaKey = await crypto.subtle.importKey("raw", uaPub, { name: "ECDH", namedCurve: "P-256" }, false, []);
  const shared = new Uint8Array(
    await crypto.subtle.deriveBits({ name: "ECDH", public: uaKey }, pair.privateKey, 256),
  ) as Bytes;
  const ikm = await hkdf(unb64(sub.auth), shared, concat(enc("WebPush: info\0"), uaPub, asPub), 32);
  const salt = crypto.getRandomValues(new Uint8Array(16)) as Bytes;
  const cek = await hkdf(salt, ikm, enc("Content-Encoding: aes128gcm\0"), 16);
  const nonce = await hkdf(salt, ikm, enc("Content-Encoding: nonce\0"), 12);
  const key = await crypto.subtle.importKey("raw", cek, "AES-GCM", false, ["encrypt"]);
  const data = concat(payload, new Uint8Array([2]) as Bytes);
  const cipher = new Uint8Array(await crypto.subtle.encrypt({ name: "AES-GCM", iv: nonce }, key, data)) as Bytes;
  const head = new Uint8Array([0, 0, 16, 0, asPub.length]) as Bytes; // 레코드 크기 4096
  return concat(salt, head, asPub, cipher);
}

async function vapid(endpoint: string, k: Keys) {
  const part = (o: unknown) => b64(enc(JSON.stringify(o)));
  const exp = Math.floor(Date.now() / 1000) + 12 * 3600;
  const unsigned = `${part({ typ: "JWT", alg: "ES256" })}.${part({ aud: new URL(endpoint).origin, exp, sub: CONTACT })}`;
  const key = await crypto.subtle.importKey("jwk", k.private_jwk, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const sig = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, enc(unsigned));
  return `vapid t=${unsigned}.${b64(sig)}, k=${k.public_key}`;
}

/** 결과: ok 보냄 / gone 없어진 기기 / fail 실패 */
async function push(sub: Sub, payload: Bytes, k: Keys): Promise<"ok" | "gone" | "fail"> {
  try {
    const r = await fetch(sub.endpoint, {
      method: "POST",
      headers: {
        authorization: await vapid(sub.endpoint, k),
        "content-encoding": "aes128gcm",
        "content-type": "application/octet-stream",
        ttl: "86400", // 꺼져 있던 휴대폰에는 하루 안에 켜지면 전달
        urgency: "high",
      },
      body: await encrypt(sub, payload),
      redirect: "manual",
      signal: AbortSignal.timeout(10000),
    });
    const detail = await r.text();
    if (r.ok) return "ok";
    if (r.status === 404 || r.status === 410) return "gone";
    console.error("push failed", new URL(sub.endpoint).host, r.status, detail.slice(0, 200));
  } catch (e) {
    console.error("push error", (e as Error).message);
  }
  return "fail";
}

async function send(auth: string, input: { date: string; text: string; students: string[] }) {
  // 로그인한 사람의 권한으로 호출해서, 보건 선생님이 아니면 여기서 막혀요.
  const msgs: Msg[] = await db("rpc/prepare_missing_push", { apikey: SERVICE, authorization: auth }, {
    p_date: input.date,
    p_text: input.text,
    p_students: input.students,
  });
  const subs: Sub[] = await db("rpc/push_targets", service(), { p_students: msgs.map((m) => m.student_id) });
  const byStudent = new Map(msgs.map((m) => [m.student_id, m]));
  const delivered = new Set<string>();
  const gone: string[] = [];
  const k = await keys();
  for (let i = 0; i < subs.length; i += 25) {
    await Promise.all(subs.slice(i, i + 25).map(async (s) => {
      const m = byStudent.get(s.user_id)!;
      const res = await push(s, enc(JSON.stringify({ title: "SDH 건강교실", body: m.body })), k);
      if (res === "ok") delivered.add(m.message_id);
      if (res === "gone") gone.push(s.endpoint);
    }));
  }
  await db("rpc/finish_push", service(), {
    p_gone: gone,
    p_failed_messages: msgs.filter((m) => !delivered.has(m.message_id)).map((m) => m.message_id),
  });
  return { pushed: delivered.size, appOnly: msgs.length - delivered.size };
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const reply = (o: unknown, status = 200) =>
    new Response(JSON.stringify(o), { status, headers: { ...cors, "content-type": "application/json" } });
  try {
    const input = await req.json();
    if (input.action === "key") return reply({ key: (await keys()).public_key });
    if (input.action === "send") return reply(await send(req.headers.get("authorization") ?? "", input));
    return reply({ message: "알 수 없는 요청이에요." }, 400);
  } catch (e) {
    console.error(e);
    return reply({ message: (e as Error).message }, e instanceof DbError ? e.status : 500);
  }
});
