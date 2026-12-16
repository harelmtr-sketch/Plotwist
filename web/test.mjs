import { publicOrigin } from './origin.mjs'
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { randomUUID } from 'node:crypto'
import { database, localHost } from './database.mjs'
import { outing, invitation } from '../supabase/functions/_shared/outings.mjs'

test('host ownership, independent browsers, reconfirmation and terminal links',async t => {
  const db = await database(true)
  t.after(() => db.close())
  const id = randomUUID()
  const other = randomUUID()
  const host = (data,owner=localHost) => db.transaction(tx=>outing(tx,owner,id,'test',data))
  const draft = { version:0,status:'proposed',destination:{name:'Park',category:'nature',address:'NY',latitude:40,longitude:-73},timeZone:'America/New_York' }
  const plan = await host(draft)
  assert.deepEqual(await host(draft),plan)
  await assert.rejects(host(null,other),{status:404})
  const token = plan.path.slice(3)
  const guest = (who,answer,revision=1,name='Sam') => db.transaction(tx=>invitation(tx,token,who,answer && {revision,name,answer}))
  await assert.rejects(guest('a','in',1,'  '),{status:400})
  await assert.rejects(guest('a','yes'),{status:400})
  await Promise.all([guest('a','in'),guest('b','unavailable')])
  await guest('a','not_feeling_it')
  assert.equal((await host()).replies.length,2)
  assert.equal((await guest('b')).own.answer,'unavailable')
  assert.equal((await guest('a')).replies,undefined)
  await db.transaction(async tx=>{
    await tx.query('set local role authenticated')
    for (const owner of [other,localHost]) {
      await tx.query("select set_config('request.jwt.claim.sub',$1,true)",[owner])
      const { rows } = await tx.query('select * from outing_responses')
      assert.equal(rows.length,owner===other ? 0 : 2)
    }
  })
  await assert.rejects(db.transaction(async tx=>{
    await tx.query('set local role anon')
    await tx.query('select * from guest_sessions')
  }),{code:'42501'})
  const confirmed = await host({...plan,status:'confirmed',quest:{id:randomUUID(),text:'Rename today',completed:false}})
  assert.equal(confirmed.replies.length,2)
  const revised = await host({...confirmed,status:'proposed',meetingAt:'2027-01-01T12:00:00Z'})
  assert.equal(revised.path,plan.path)
  assert.equal(revised.previousCount,2)
  assert.equal(revised.replies.length,0)
  await assert.rejects(guest('b','in'),{status:409})
  await guest('a','in',2)
  const final = await host({...revised,status:'confirmed'})
  const done = await host({...final,status:'completed',quest:{...final.quest,completed:true}})
  assert.ok(done.completedAt)
  await assert.rejects(host({...done,status:'proposed'}),{status:409})
  assert.equal((await guest('a')).status,'completed')
  await assert.rejects(guest('a','in',2),{status:410})
})

test('cancel revokes writes, invalid and expired links disclose nothing', async t => {
  const db = await database(true)
  t.after(() => db.close())
  const id = randomUUID()
  const host = body => db.transaction(tx => outing(tx,localHost,id,'secret',body))
  const guest = (token,body) => db.transaction(tx => invitation(tx,token,'one',body))
  const data = { version:0,status:'proposed',destination:{name:'Park',category:'nature',address:'NY',latitude:40,longitude:-73},timeZone:'America/New_York' }
  await assert.rejects(host({...data,timeZone:'bogus'}),{status:400})
  const plan = await host(data)
  const token = plan.path.slice(3)
  await assert.rejects(guest('bogus'),{status:404})
  const cancelled = await host({...plan,status:'cancelled'})
  assert.deepEqual(await guest(token),{status:'cancelled'})
  await assert.rejects(guest(token,{name:'Sam',answer:'in',revision:1}),{status:410})
  await assert.rejects(host({...cancelled,status:'confirmed'}),{status:409})
  await db.query("update outing_invites set expires_at=now()-interval '1 minute'")
  await assert.rejects(guest(token),{status:404})
})

test('public origins require an HTTPS domain with no credentials, path or loopback', () => {
  assert.equal(publicOrigin('https://invite.example.com'), true)
  for (const bad of [undefined, 'http://invite.example.com', 'https://localhost', 'https://api.localhost',
    'https://127.0.0.1', 'https://[::1]', 'https://user@example.com', 'https://example.com/',
    'https://example.com?redirect', 'https://example.com#test']) assert.equal(publicOrigin(bad), false)
})

test('party size is independent of invites, revision and confirmation', async t => {
  const db = await database(true)
  t.after(() => db.close())
  for (const category of ['museum','library','theater','mini-golf','market']) {
    const id = randomUUID()
    const host = data => db.transaction(tx => outing(tx,localHost,id,'test',data))
    const plan = await host({version:0,status:'proposed',partySize:6,timeZone:'UTC',
      destination:{category,name:'Venue',address:'Address',latitude:40,longitude:-73}})
    assert.equal((await host()).partySize,6)
    for (const partySize of [0,-1,1.5,'3']) await assert.rejects(host({...plan,partySize}),{status:400})
    const confirmed = await host({...plan,status:'confirmed',partySize:4})
    assert.equal(confirmed.replies.length,0)
    assert.equal(confirmed.revision,plan.revision)
    assert.equal(confirmed.partySize,4)
    assert.equal(confirmed.path,plan.path)
    assert.equal((await host({...confirmed,status:"completed"})).partySize,4)
  }
})
