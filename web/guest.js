const el = selector => document.querySelector(selector)
const buttons = document.querySelectorAll('form button[value]')
const hosted = location.pathname.startsWith('/Plotwist/')
const token = location.hash.slice(1)
const url = hosted ? 'https://jrecbwewnacuuucqeysw.supabase.co/functions/v1/invites/guest'
  : location.pathname.replace('/p/', '/api/guest/')

// Safari can block cross-site cookies. Keep a random per-invite browser credential instead.
function guestSession() {
  const credential = btoa(String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32))))
    .replaceAll('+','-').replaceAll('/','_').slice(0,43)
  try {
    const key = 'plotwist-guest:' + token
    const saved = localStorage.getItem(key)
    if (saved && /^[\w-]{43}$/.test(saved)) return {credential:saved, remembered:true}
    localStorage.setItem(key, credential)
    return {credential, remembered:true}
  } catch { return {credential, remembered:false} }
}
const session = hosted && guestSession()
if (hosted) addEventListener('hashchange', () => location.reload())
const activities = {coffee:'Get coffee',bowling:'Go bowling',food:'Grab a bite',nature:'Explore a park',arcade:'Hit the arcade',museum:'Visit a museum',theater:'See a show',library:'Browse a library','mini-golf':'Play mini golf',market:'Explore a market',beach:'Head to the beach',pool:'Play pool',cinema:'Catch a movie'}
let coolingDown = false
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
  el('#activity').textContent = activities[d.category]+'.'
  el('#confirmed').hidden = plan.status !== 'confirmed'
  el('#venue').textContent = d.name
  el('#address').textContent = d.address
  el('#directions').href = 'https://maps.apple.com/?daddr='+d.latitude+','+d.longitude
  el('#time').textContent = plan.meetingAt ? new Date(plan.meetingAt).toLocaleString(undefined,{
    weekday:'short',month:'short',day:'numeric',hour:'numeric',minute:'2-digit',timeZone:plan.timeZone,timeZoneName:'short'
  }) : 'Time TBD'
  el('#quest').hidden = !plan.quest
  el('#quest span').textContent = plan.quest || ''
  const stale = plan.own && plan.own.revision !== plan.revision
  if (changed || sent) { editing = false; clearFailure() }
  if (!editing) {
    select(stale ? null : plan.own?.answer)
    el('input').value = plan.own?.name || ''
    const saved = plan.own && !stale
    el('#question').textContent = saved ? 'Response sent' : 'Are you coming?'
    el('#question').classList.toggle('saved', Boolean(saved))
    el('#summary').textContent = saved ? plan.own.name + ' · Tap another answer to change it.' : ''
    el('#edit').hidden = !saved
    el('#identity').hidden = true
    el('#send').textContent = saved ? 'Update response' : 'Send response'
  }
  el('#notice').textContent = changed || stale ? 'The plan changed. Confirm again.' :
    sent && !plan.remembered ? 'Browser storage is off. A new reply may count twice.' : ''
}
function clearFailure() {
  if (coolingDown) return
  el('#failure').textContent = ''
  el('#send').textContent = current?.own?.revision === current?.revision ? 'Update response' : 'Send response'
}

async function refresh(submission) {
  if (pending || (submission && coolingDown)) return
  pending = true
  el('#retry').hidden = true
  el('#notice').textContent = ''
  if (submission) {
    clearFailure()
    el('#question').textContent = 'Are you coming?'
    el('#question').classList.remove('saved')
    el('#summary').textContent = ''
    el('#edit').hidden = true
    el('#identity').hidden = false
    el('#send').textContent = 'Sending…'
    el('#send').setAttribute('aria-busy','true')
    for (const item of el('form').elements) item.disabled = true
  }
  try {
    const body = hosted ? {token, credential:session.credential, reply:submission} : submission
    const response = await fetch(url,{signal:AbortSignal.timeout(15000),...(body && {
      method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(body)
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
    const plan = await response.json()
    if (hosted) plan.remembered = session.remembered
    render(plan,Boolean(submission))
  } catch (error) {
    const limited = error === 429
    const message = 'Too many tries. Try again in a minute.'
    if (submission) {
      el('#failure').classList.toggle('limited', limited)
      el('#failure').textContent = limited ? message : error === 400 ? 'Check your display name.' :
        error instanceof TypeError ? 'Not sent. Check your connection.' : 'Couldn’t confirm your reply. Try again.'
      if (limited) {
        coolingDown = true
        el('#send').textContent = 'Send response'
        setTimeout(() => {
          coolingDown = false
          el('#send').disabled = pending
          if (!pending) clearFailure()
        }, 60000)
      } else el('#send').textContent = 'Try again'
    } else {
      el('#notice').textContent = limited ? message : 'Couldn’t load the plan. Check your connection.'
      el('#retry').hidden = false
    }
  } finally {
    el('#loading').hidden = true
    el('#send').removeAttribute('aria-busy')
    pending = false
    for (const item of el('form').elements) item.disabled = false
    el('#send').disabled = coolingDown
  }
}
for (const button of buttons) button.onclick = () => {
  editing = true
  clearFailure()
  select(button.value)
  el('#notice').textContent = ''
  if (!coolingDown && current.own && el('input').value === current.own.name) {
    el('#identity').hidden = true
    refresh({name:current.own.name,answer:selection,revision:current.revision})
  } else if (!el('input').value) el('input').focus()
}
el('#edit').onclick = () => {
  editing = true
  el('#identity').hidden = false
  el('input').focus()
}
el('input').oninput = () => { editing = true; clearFailure() }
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
