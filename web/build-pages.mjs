// Build an allowlisted static artifact. Never publish the server or local database.
import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { createHash } from 'node:crypto'
const output = new URL('./pages/', import.meta.url)
await mkdir(output, { recursive: true })
const script = await readFile(new URL('guest.js', import.meta.url))
const hash = createHash('sha256').update(script).digest('base64')
const html = (await readFile(new URL('index.html', import.meta.url), 'utf8'))
  .replace('<title>', `<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'sha256-${hash}'; style-src 'unsafe-inline'; connect-src https://jrecbwewnacuuucqeysw.supabase.co; base-uri 'none'; form-action 'none'">
<title>`)
  .replace('<script src="/guest.js"></script>', () => '<script>' + script + '</script>')
await writeFile(new URL('index.html', output), html)
