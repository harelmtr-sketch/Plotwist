const el = selector => document.querySelector(selector)
const buttons = document.querySelectorAll('form button[value]')
const url = location.pathname.replace('/p/', '/api/guest/')
const activities = {coffee:'Get coffee',bowling:'Go bowling',food:'Grab a bite',nature:'Explore a park',arcade:'Hit the arcade',beach:'Head to the beach',pool:'Play pool',cinema:'Catch a movie'}
let current, selection, pending = false, editing = false
function select(value) {
  selection = value
  for (const button of buttons) button.setAttribute('aria-pressed',button.value === value)
  el('#identity').hidden = !value
}
function render(plan,sent) {
  if (['completed','cancelled'].includes(plan.status)) {
    el('#plan').hidden = true
    el('#notice').textContent = plan.status === 'completed' ? 'This outing has ended.' : 'This outing was cancelled.'
    return
  }
  const changed = current && current.revision !== plan.revision
  current = plan
  const d = plan.destination
  el('#plan').hidden = false
  el('#activity').textContent = activities[d.category] + (plan.status === 'confirmed' ? ' · Confirmed' : ' · Proposed')
  el('#venue').textContent = d.name
  el('#address').textContent = d.address
  el('#directions').href = 'https://maps.apple.com/?daddr='+d.latitude+','+d.longitude
  el('#time').textContent = plan.meetingAt ? new Date(plan.meetingAt).toLocaleString(undefined,{
    weekday:'short',month:'short',day:'numeric',hour:'numeric',minute:'2-digit',timeZone:plan.timeZone,timeZoneName:'short'
  }) : 'Time TBD'
  el('#quest').hidden = !plan.quest
  el('#quest').textContent = 'Side quest · '+plan.quest
  const stale = plan.own && plan.own.revision !== plan.revision
  if (changed || sent) editing = false
  if (!editing) {
    select(stale ? null : plan.own?.answer)
    el('input').value = plan.own?.name || ''
    el('#send').textContent = plan.own && !stale ? 'Update response' : 'Send response'
  }
  el('#notice').textContent = changed || stale ? 'The plan changed. Confirm again.' :
    sent ? 'Response sent.' + (plan.remembered ? '' : ' Cookies are off. A new reply may count twice.') :
    plan.own ? 'Your response is saved.' : ''
}
async function refresh(submission) {
  if (pending) return
  pending = true
  el('#retry').hidden = true
  if (submission) {
    el('#notice').textContent = 'Sending…'
    for (const item of el('form').elements) item.disabled = true
  }
  try {
    const response = await fetch(url,{signal:AbortSignal.timeout(10000),...(submission && {
      method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(submission)
    })})
    if (response.status === 409 || response.status === 410) {
      editing = false
      select(null)
      return setTimeout(()=>refresh(),0)
    }
    if (response.status === 404) {
      el('#plan').hidden = true
      el('#notice').textContent = 'This invitation is unavailable.'
      return
    }
    if (!response.ok) throw response.status
    render(await response.json(),Boolean(submission))
  } catch (error) {
    el('#notice').textContent = error === 429 ? 'Too many requests. Try again later.' :
      error === 400 ? 'Check your display name.' : 'Couldn’t sync. Check your connection and try again.'
    el('#retry').hidden = false
  } finally {
    pending = false
    for (const item of el('form').elements) item.disabled = false
  }
}
for (const button of buttons) button.onclick = () => {
  editing = true
  select(button.value)
  el('#notice').textContent = ''
  if (!el('input').value) el('input').focus()
}
el('input').oninput = () => { editing = true }
el('form').onsubmit = event => {
  event.preventDefault()
  const name = el('input').value.trim()
  if (!name || !selection) return void (el('#notice').textContent = 'Enter a display name and select a reply.')
  refresh({name,answer:selection,revision:current.revision})
}
el('#retry').onclick = () => refresh()
document.onvisibilitychange = () => { if (!document.hidden) refresh() }
setInterval(()=>{ if (!document.hidden && !editing) refresh() },15000)
refresh()
