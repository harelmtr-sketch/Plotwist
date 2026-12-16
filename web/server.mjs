import { publicOrigin } from './origin.mjs'
import { createServer } from 'node:http'
import { randomBytes } from 'node:crypto'
import { readFile, mkdir, writeFile } from 'node:fs/promises'
import { database, localHost } from './database.mjs'
import { check, invitation, outing, uuid } from '../supabase/functions/_shared/outings.mjs'

const local = process.env.LOCAL_ONLY === '1'
const port = Number(process.env.PORT || 8787)
const origin = local ? 'http://127.0.0.1:'+port : process.env.PUBLIC_ORIGIN
const random = () => randomBytes(32).toString('base64url')
const localDir = new URL('./.local-data/',import.meta.url)
async function localSecret() {
  await mkdir(localDir,{recursive:true,mode:0o700})
  const file = new URL('invite.key',localDir)
  try { await writeFile(file,random(),{flag:'wx',mode:0o600}) }
  catch (error) { if (error.code !== 'EEXIST') throw error }
  return readFile(file,'utf8')
}
const secret = local ? await localSecret() : process.env.INVITE_SECRET
if (!local) {
  check(publicOrigin(origin) && secret?.length >= 32)
  check(publicOrigin(process.env.SUPABASE_URL) && process.env.SUPABASE_PUBLISHABLE_KEY?.startsWith('sb_publishable_') && process.env.DATABASE_URL)
}
const db = await database(local, local ? new URL('pg',localDir).pathname : undefined)
const page = await readFile(new URL('index.html',import.meta.url))
const script = await readFile(new URL('guest.js',import.meta.url))

async function authenticate(header) {
  if (local && header === 'Bearer simulator') return localHost
  check(!local && header?.startsWith('Bearer '),401)
  const response = await fetch(process.env.SUPABASE_URL+'/auth/v1/user', {
    headers:{ authorization:header, apikey:process.env.SUPABASE_PUBLISHABLE_KEY },
    signal:AbortSignal.timeout(6000)
  })
  check(response.ok,401)
  const user = await response.json()
  check(uuid.test(user.id),401)
  return user.id
}

const limits = new Map()
setInterval(() => limits.clear(),60000).unref()
function limit(key, maximum) {
  const count = (limits.get(key) ?? 0)+1
  limits.set(key,count)
  check(count <= maximum,429)
}
async function read(req) {
  check(req.headers['content-type']?.startsWith('application/json'))
  let text = ''
  req.setEncoding('utf8')
  for await (const chunk of req) {
    text += chunk
    check(text.length <= 8192,413)
  }
  try {
    const json = JSON.parse(text)
    check(json && typeof json === 'object' && !Array.isArray(json))
    return json
  } catch { check(false) }
}

const server = createServer(async (req,res) => {
  res.setHeader('Cache-Control','no-store')
  res.setHeader('Referrer-Policy','no-referrer')
  res.setHeader('X-Robots-Tag','noindex, nofollow')
  res.setHeader('Content-Security-Policy',"default-src 'none'; script-src 'self'; style-src 'unsafe-inline'; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'")
  res.setHeader('X-Content-Type-Options','nosniff')
  try {
    limit(req.socket.remoteAddress,300)
    const method = req.method
    const path = req.url.split('?')[0]
    const [,kind,token] = path.match(/^\/(p|api\/guest|api\/outings)\/([\w-]+)$/) ?? []
    if (method === 'GET' && (kind === 'p' || path === '/guest.js')) {
      res.setHeader('Content-Type',kind ? 'text/html; charset=utf-8' : 'text/javascript')
      return res.end(kind ? page : script)
    }
    let result
    if (kind === 'api/outings') {
      check(uuid.test(token),404)
      check(['GET','PUT','DELETE'].includes(method),405)
      const host = await authenticate(req.headers.authorization)
      const data = method === 'PUT' ? await read(req) : null
      result = await db.transaction(tx => outing(tx,host,token.toLowerCase(),secret,data,method === 'DELETE'))
    } else {
      check(kind === 'api/guest' && token.length === 43,404)
      check(['GET','POST'].includes(method),405)
      const posting = method === 'POST'
      if (posting) {
        check(req.headers.origin === origin || (local && req.headers.origin === 'http://localhost:'+port),403)
        limit(token,100)
        limit('post:'+req.socket.remoteAddress,30)
      }
      const data = posting ? await read(req) : null
      const cookie = req.headers.cookie?.match(/(?:^|; )guest=([\w-]{43})(?:;|$)/)?.[1]
      const credential = cookie || random()
      result = await db.transaction(tx => invitation(tx,token,credential,data))
      if (!cookie) res.setHeader('Set-Cookie',`guest=${credential}; Path=${path}; Max-Age=7776000; HttpOnly; SameSite=Strict${local?'':'; Secure'}`)
      result.remembered = Boolean(cookie)
    }
    res.setHeader('Content-Type','application/json')
    res.end(JSON.stringify(result))
  } catch (err) {
    res.statusCode = err.code === '23505' ? 409 : err.status || 500
    if (res.statusCode >= 500) console.error('Invitation request failed',res.statusCode)
    res.end()
  }
}).listen(port,'127.0.0.1',() => console.log('Invitation service listening on loopback',port))

if (local) {
  for (const signal of ['SIGINT','SIGTERM']) process.once(signal, () => {
    server.close(async () => { await db.close(); process.exit(0) })
  })
}
