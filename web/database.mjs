import { readFile } from 'node:fs/promises'
import pg from 'pg'

export const localHost = '11111111-1111-4111-8111-111111111111'

export async function database(local, directory) {
  if (local) {
    const { PGlite } = await import('@electric-sql/pglite')
    const db = new PGlite(directory)
    if ((await db.query("select to_regclass('public.outings') as existing")).rows[0].existing) return db
    await db.exec(`
      create role anon;
      create role authenticated;
      create schema auth;
      create table auth.users (id uuid primary key);
      insert into auth.users values ('${localHost}');
      create function auth.uid() returns uuid language sql as
        $$ select current_setting('request.jwt.claim.sub', true)::uuid $$;
      grant usage on schema auth to authenticated;
    `)
    await db.exec(await readFile(new URL('../supabase/migrations/0007_outings.sql', import.meta.url), 'utf8'))
    return db
  }
  const pool = new pg.Pool({ connectionString: process.env.DATABASE_URL, ssl: { rejectUnauthorized: true } })
  return {
    async transaction(run) {
      const client = await pool.connect()
      try {
        await client.query('begin')
        const result = await run(client)
        await client.query('commit')
        return result
      } catch (error) {
        await client.query('rollback')
        throw error
      } finally {
        client.release()
      }
    }
  }
}
