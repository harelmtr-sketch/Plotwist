import pg from "npm:pg@8.23.1"
import { check, invitation, outing, uuid } from "../_shared/outings.mjs"

const site = "https://harelmtr-sketch.github.io"
const pool = new pg.Pool({
  connectionString: Deno.env.get("SUPABASE_DB_URL"),
  max: 2, idleTimeoutMillis: 10000, connectionTimeoutMillis: 7000,
})
const secret = Deno.env.get("PLOTWIST_INVITE_SECRET")
const headers = {
  "Cache-Control": "no-store",
  "Access-Control-Allow-Origin": site,
  "Access-Control-Allow-Headers": "content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
}

// Per-worker backstop. The platform can start multiple workers.
const limits = new Map<string, number>()
setInterval(() => limits.clear(), 60000)
function limit(key: string, max: number) {
  const count = (limits.get(key) ?? 0) + 1
  check(count <= max, 429)
  limits.set(key, count)
}

async function host(req: Request) {
  const authorization = req.headers.get("authorization") ?? ""
  check(authorization.startsWith("Bearer "), 401)
  const result = await fetch(Deno.env.get("SUPABASE_URL") + "/auth/v1/user", {
    headers: { authorization, apikey: Deno.env.get("SUPABASE_ANON_KEY")! },
    signal: AbortSignal.timeout(6000),
  })
  check(result.ok, 401)
  const user = await result.json()
  check(uuid.test(user.id), 401)
  return user.id
}

async function payload(req: Request) {
  check(req.headers.get("content-type")?.startsWith("application/json"))
  let size = 0
  const decoder = new TextDecoder()
  let text = ""
  for await (const chunk of req.body!) {
    size += chunk.byteLength
    check(size <= 8192, 413)
    text += decoder.decode(chunk, { stream: true })
  }
  const data = JSON.parse(text + decoder.decode())
  check(data && typeof data === "object" && !Array.isArray(data))
  return data
}

Deno.serve(async req => {
  try {
    if (req.method === "OPTIONS") return new Response(null, { headers })
    check(secret && secret.length >= 32, 503)
    const path = new URL(req.url).pathname
    const ip = req.headers.get("x-forwarded-for")?.split(",")[0] ?? "unknown"
    limit(ip, 300)
    let run
    if (path === "/invites/guest") {
      check(req.method === "POST" && req.headers.get("origin") === site, 403)
      const { token, credential, reply } = await payload(req)
      for (const value of [token, credential]) {
        check(typeof value === "string" && /^[\w-]{43}$/.test(value), 404)
      }
      if (reply) {
        limit("reply:" + ip, 30)
        limit("invite:" + token, 100)
      }
      run = (tx: pg.PoolClient) => invitation(tx, token, credential, reply)
    } else {
      const id = path.match(/^\/invites\/api\/outings\/([\w-]+)$/)?.[1] ?? ""
      check(uuid.test(id), 404)
      check(["PUT", "GET", "DELETE"].includes(req.method), 405)
      const owner = await host(req)
      const data = req.method === "PUT" ? await payload(req) : null
      run = (tx: pg.PoolClient) => outing(tx, owner, id.toLowerCase(), secret, data, req.method === "DELETE")
    }
    const tx = await pool.connect()
    try {
      await tx.query("begin")
      const result = await run(tx)
      await tx.query("commit")
      return Response.json(result, { headers })
    } catch (err) {
      await tx.query("rollback")
      throw err
    } finally {
      tx.release()
    }
  } catch (err) {
    const e = err as { status?: number, code?: string }
    const status = err instanceof SyntaxError ? 400 : e.code === "23505" ? 409 : e.status ?? 500
    if (status >= 500) console.error("Invite request failed", e.code ?? "unknown")
    return new Response(null, { status, headers })
  }
})
