import { createHash, createHmac } from 'node:crypto'
import { isDeepStrictEqual } from 'node:util'

export const uuid = /^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/i
export const hash = value => createHash('sha256').update(value).digest('hex')
export function check(condition, status = 400) {
  if (!condition) throw Object.assign(new Error('Rejected request'), { status })
}
function label(value, length) {
  check(typeof value === 'string' && value.trim() && [...value].length <= length && !/[\x00-\x1f]/.test(value))
  return value.trim()
}
function snapshot(body) {
  const { destination: d, meetingAt, timeZone, quest } = body
  check(d && ['coffee','bowling','nature','food','cinema','pool','beach','arcade','museum','theater','library','mini-golf','market'].includes(d.category))
  if (body.partySize !== undefined) check(Number.isSafeInteger(body.partySize) && body.partySize > 0)
  check(Number.isFinite(d.latitude) && Math.abs(d.latitude) <= 90)
  check(Number.isFinite(d.longitude) && Math.abs(d.longitude) <= 180)
  check(typeof timeZone === 'string')
  try { new Intl.DateTimeFormat('en', { timeZone }) } catch { check(false) }
  if (meetingAt != null) {
    check(typeof meetingAt === 'string' && Number.isFinite(Date.parse(meetingAt)))
    check(new Date(meetingAt).toISOString().replace('.000Z','Z') === meetingAt)
  }
  if (quest) check(uuid.test(quest.id) && typeof quest.completed === 'boolean')
  return {
    destination: { name: label(d.name, 256), category: d.category, address: label(d.address, 512),
      latitude: d.latitude, longitude: d.longitude },
    ...(body.partySize !== undefined && {partySize:body.partySize}),
    meetingAt: meetingAt ?? null, timeZone,
    quest: quest ? { id: quest.id, text: label(quest.text, 512), completed: quest.completed } : null
  }
}
const terminal = status => ['completed','cancelled'].includes(status)
const one = async (tx, sql, params) => (await tx.query(sql, params)).rows[0]

async function save(tx, host, id, token, old, body) {
  const next = snapshot(body)
  const { status, version } = body
  const prior = old?.snapshot
  if (old && old.version === version + 1 && old.status === status && isDeepStrictEqual(prior, next)) return old
  check(version === (old?.version ?? 0) && !terminal(old?.status), 409)
  const revised = old && (!isDeepStrictEqual(next.destination, prior.destination) ||
    next.meetingAt !== prior.meetingAt || next.timeZone !== prior.timeZone)
  if (!old || revised) check(status === 'proposed', 409)
  else check(status === old.status || status === 'cancelled' ||
    (status === 'confirmed' && old.status === 'proposed') ||
    (status === 'completed' && old.status === 'confirmed'), 409)

  const row = old ? await one(tx, `update outings set snapshot=$2, status=$3, version=version+1,
    revision=revision+$4, updated_at=now(),
    completed_at=case when $3='completed' then now() end,
    cancelled_at=case when $3='cancelled' then now() end where id=$1 returning *`,
    [id,next,status,revised ? 1 : 0]) :
    await one(tx, "insert into outings(id,host_id,status,revision,snapshot) values($1,$2,'proposed',1,$3) returning *", [id,host,next])
  if (!old || revised) await tx.query('insert into outing_revisions(outing_id,revision,snapshot) values($1,$2,$3)', [id,row.revision,next])
  if (!old) await tx.query('insert into outing_invites(outing_id,token_hash) values($1,$2)', [id,hash(token)])
  else await tx.query(`update outing_invites set expires_at=now()+case when $2 then interval '30 days' else interval '90 days' end where outing_id=$1`, [id,terminal(status)])

  const q = next.quest
  if (prior?.quest && prior.quest.id !== q?.id) {
    await tx.query("update quest_instances set state='abandoned' where outing_id=$1 and state='active'", [id])
  }
  if (q) {
    const state = q.completed ? 'completed' : terminal(status) ? 'abandoned' : 'active'
    if (q.id !== prior?.quest?.id) {
      await tx.query(`insert into quest_instances(id,host_id,outing_id,challenge,state,completed_at)
        values($1,$2,$3,$4,$5,case when $5='completed' then now() end)`, [q.id,host,id,q.text,state])
    } else {
      check(prior.quest.text === q.text && (!prior.quest.completed || q.completed),409)
      await tx.query(`update quest_instances set state=$2,completed_at=case when $2='completed' then now() end
        where outing_id=$1 and state='active'`, [id,state])
    }
  }
  return row
}

export async function outing(tx, host, id, secret, body, remove = false) {
  const token = createHmac('sha256',secret).update(id).digest('base64url')
  let row = await one(tx,'select * from outings where id=$1 and host_id=$2 for update',[id,host])
  if (remove) {
    check(row?.status === 'completed',409)
    await tx.query('delete from outings where id=$1 and host_id=$2',[id,host])
    return {}
  }
  if (body) row = await save(tx,host,id,token,row,body)
  check(row,404)
  const replies = await tx.query(`select guest_id as id, display_name as name, answer from outing_responses
    where outing_id=$1 and revision=$2 order by updated_at`, [id,row.revision])
  const previous = await one(tx,`select count(distinct guest_id)::int as n from outing_responses r
    where outing_id=$1 and revision<$2 and not exists
    (select from outing_responses where outing_id=$1 and revision=$2 and guest_id=r.guest_id)`, [id,row.revision])
  return { ...row.snapshot, id, status:row.status, version:row.version, revision:row.revision,
    completedAt:row.completed_at && new Date(row.completed_at).toISOString().replace(/\.\d+Z$/,'Z'),
    path:'/p/'+token, replies:replies.rows, previousCount:previous.n }
}

export async function invitation(tx, token, credential, body) {
  const row = await one(tx,`select o.* from outings o join outing_invites i on o.id=i.outing_id
    where token_hash=$1 and revoked_at is null and expires_at>now() for update of o`, [hash(token)])
  check(row,404)
  const { id, revision, status, snapshot: plan } = row
  if (terminal(status)) {
    check(!body,410)
    return { status }
  }
  const key = hash(credential)
  if (body) {
    check(body.revision === revision,409)
    const name = label(body.name,40)
    check(['in','not_feeling_it','unavailable'].includes(body.answer))
    const guest = await one(tx,`insert into guest_sessions(outing_id,credential_hash) values($1,$2)
      on conflict (outing_id,credential_hash) do update set expires_at=excluded.expires_at returning id`, [id,key])
    await tx.query(`insert into outing_responses(outing_id,revision,guest_id,display_name,answer)
      values($1,$2,$3,$4,$5) on conflict (outing_id,revision,guest_id)
      do update set display_name=excluded.display_name,answer=excluded.answer,updated_at=now()`,
      [id,revision,guest.id,name,body.answer])
  }
  const own = await one(tx,`select display_name as name, answer, revision from outing_responses r
    join guest_sessions s on r.guest_id=s.id and r.outing_id=s.outing_id
    where r.outing_id=$1 and s.credential_hash=$2 and s.expires_at>now() order by revision desc limit 1`, [id,key])
  return { ...plan, quest:plan.quest?.text, status, revision, own }
}
