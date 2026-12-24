
// Public sample data only. This tab's demo session is not an admin credential.
const sandbox = (() => {
  const prefix = 'gw.demo.'
  const page = location.pathname.split('/').pop().replace(/\.html$/, '')
  const login = !page || page === 'index'
  const read = name => sessionStorage.getItem(prefix + name)
  const write = (name, value) => sessionStorage.setItem(prefix + name, value)
  function clear() {
    for (const key of Object.keys(sessionStorage)) {
      if (key.startsWith(prefix)) sessionStorage.removeItem(key)
    }
  }
  function start() { write('active', Date.now()) }
  function leave() { clear(); location.replace('/') }
  function check() {
    const last = Number(read('active'))
    if (!last || (read('timeout') !== 'off' && Date.now() - last >= 1200000)) {
      leave()
      return false
    }
    return true
  }
  if (login) {
    document.addEventListener('submit', event => {
      event.preventDefault()
      event.stopImmediatePropagation()
      clear()
      start()
      location.replace('/dashboard')
    }, true)
  } else {
    check()
    setInterval(check, 15000)
    for (const event of ['pointerdown','keydown','scroll']) {
      document.addEventListener(event, () => {
        if (check() && Date.now() - Number(read('active')) > 1000) start()
      }, { passive: true, capture: true })
    }
    document.addEventListener('click', event => {
      if (event.target.closest('.logout-item')) {
        event.preventDefault()
        leave()
      }
    }, true)
  }
  function log(message, icon="pen") {
    const history = JSON.parse(read('history') || '[]')
    history.unshift({message,icon,at:Date.now()})
    write('history', JSON.stringify(history.slice(0, 8)))
  }
  return { read, write, log, reset() { clear(); start(); location.reload() } }
})()
// Synthetic roster shared by dashboard, reports, directory searches and exports.
// Anchor dates to the start of this tab's session in Malaysia.
function demoRoster() {
  const day = 86400000
  const today = new Date(Date.now() + 8 * 3600000).toISOString().slice(0,10)
  const anchor = sandbox.read('anchor') || today
  sandbox.write('anchor', anchor)
  const end = Date.parse(anchor)
  const date = days => new Date(end - days * day).toISOString().slice(0,10)
  const first = ['Aina','Hafiz','Mei Lin','Daniel','Priya','Adam','Sofia','Ravi','Nadia','Ethan','Farah','Ryan','Lina','Amir','Hana','Irfan','Nurul','Arun','Chloe','Hakim']
  const last = ['Tan','Aziz','Lee','Rahman','Lim','Ismail','Wong','Zain','Chan','Yusof']
  function person(id, days) {
    const i = id - 1
    return {id, full_name: first[i%20] + ' ' + last[(i*3+Math.floor(i/20))%10],
      email:'sample'+id+'@example.invalid', phone:'Demo '+id,
      gender:i%2 ? 'Male':'Female', created_at:date(days),
      status:'Approved', application_status:'approved', qualification:'BSc Nutrition',
      specializations:'Nutrition education', about:'Sample profile for the GlucoWise portfolio.'}
  }
  const patients = Array.from({length:70}, (_,i) => person(i+31, i<4 ? [1,3,6,9][i] : 10+Math.floor((i-4)*4.91+10*Math.sin((i-4)/3))))
  const applications = [0,2,5,8,12,4,10,16,24,37,51,72,106,119,141,180,201,216,270,317,7,45,91].map((days,i)=>{
    const row = person(i+1,days)
    const review = JSON.parse(sandbox.read('review.'+row.id) || '{}')
    const status = i<5 ? review.status || 'pending' : i<20 ? 'approved':'rejected'
    return {...row, application_status:status, status:status[0].toUpperCase()+status.slice(1),
      reason:review.reason || 'Incomplete profile', reviewed:i<5 ? anchor : date(days-2)}
  })
  const nutritionists = applications.filter(a=>a.application_status==='approved').map(a=>({...a,created_at:a.reviewed}))
  const pendingApplications = applications.filter(a=>a.application_status==='pending')
  const rejected = applications.filter(a=>a.application_status==='rejected')
  const recentActivity = [
    ...patients.map(r=>[r.created_at,'user-plus',r.full_name+' registered as a patient']),
    ...applications.map(r=>[r.created_at,'file-alt',r.full_name+' applied as a nutritionist']),
    ...applications.slice(5).map(r=>[r.reviewed,r.application_status==='approved'?'check':'times',r.full_name+' · Application '+r.application_status])
  ].sort((a,b)=>b[0].localeCompare(a[0]))
  return {patients,applications,nutritionists,pendingApplications,rejected,recentActivity,end,date}
}
const demoRows = demoRoster()
function demoBuckets(period) {
  const monthly = period === 12
  const dates = Array.from({length:period}, (_,i)=>{
    const d = new Date(demoRows.end)
    if (monthly) d.setUTCMonth(d.getUTCMonth()+i-11,1)
    else d.setUTCDate(d.getUTCDate()+i-period+1)
    return d
  })
  const labels = dates.map(d=>d.toLocaleDateString('en-GB',{timeZone:'UTC',month:'short',day:monthly?undefined:'numeric'}))
  const prefix = d => d.toISOString().slice(0,monthly?7:10)
  const counts = (rows, field='created_at') => dates.map(d=>rows.filter(r=>r[field].startsWith(prefix(d))).length)
  return {labels,counts}
}

for (const row of [...demoRows.patients,...demoRows.applications,...demoRows.nutritionists]) {
  row.formatted_date = new Date(row.created_at).toLocaleDateString('en-US', { timeZone:'UTC', month:'short', day:'numeric', year:'numeric' })
}
async function searchDemo(path){
 const url=new URL(path,location.href),q=url.searchParams
 const items=demoRows[url.pathname.match(/search-(\w+)/)?.[1]]
 if(!items)return Response.json({success:false,error:'Read-only demo'})
 const rows=items.filter(r=>['full_name','email','phone','qualification'].some(k=>String(r[k] || '').toLowerCase().includes((q.get('search')||'').toLowerCase()))&&(!q.get('gender')||q.get('gender')==='all'||r.gender.toLowerCase()===q.get('gender').toLowerCase())&&(!q.get('date_from')||r.created_at>=q.get('date_from'))&&(!q.get('date_to')||r.created_at<=q.get('date_to')))
 const data=rows.filter(r=>!q.get('status')||q.get('status')==='all'||q.get('status')===r.application_status)
 const counts={total:rows.length}
 for(const r of rows)counts[r.application_status]=(counts[r.application_status]||0)+1
 return Response.json({success:true,data,counts,count:data.length})
}
document.addEventListener('click',e=>{if(e.target.closest('a[href^=mailto],a[href^=tel]')){e.preventDefault();alert('Demo only. Contact disabled.')}},true)
;(()=>{
const page=location.pathname.split('/').pop().replace('.html','')
 if(/^application-details-[23]$/.test(page)) {
   location.replace('/application-details-1?id='+page.slice(-1))
   return
 }
 const id=Number(new URLSearchParams(location.search).get('id')||1)
 const candidate=demoRows.applications.find(row=>row.id===id)
 if(page==='application-details-1'&&!candidate){ location.replace('/applications'); return }
 const key='gw.demo.review.'+id
 const state=candidate?.application_status
 const pending=state==='pending', rejected=state==='rejected'
 const appNumber='#APP'+String(id).padStart(5,'0')

 for (const row of [...demoRows.patients, ...demoRows.nutritionists]) row.full_name = sandbox.read('profile.' + row.id) || row.full_name
const one=s=>document.querySelector(s),all=s=>document.querySelectorAll(s)
function notify(text){
 const toast=document.createElement('div');toast.className='gw-toast';toast.role='status';toast.textContent=text
 document.body.append(toast);setTimeout(()=>toast.remove(),3500)
}
function confirmReview(status){
 const reject=status==='rejected', verb=reject?'Reject':'Approve'
 const dialog=document.createElement('dialog')
 dialog.className='gw-dialog';dialog.setAttribute('aria-labelledby','review-title')
 dialog.innerHTML='<h2 id="review-title">'+verb+' this application?</h2><p>'+candidate.full_name+' · '+appNumber+'</p><p>'+(reject?'The application will move to Rejected.':'The applicant will appear in Nutritionists.')+' Only this demo tab will change.</p>'+(reject?'<label>Reason for rejection<select><option>Missing documents</option><option>Incomplete profile</option><option>Qualification needs verification</option></select></label>':'')+'<footer><button autofocus>Cancel</button><button class="confirm '+status+'">'+verb+' application</button></footer>'
 document.body.append(dialog)
 dialog.onclose=()=>dialog.remove()
 dialog.querySelector('button').onclick=()=>dialog.close()
 dialog.querySelector('.confirm').onclick=()=>{
  try{
   if (sandbox.read('review.'+id)) {location.reload();return}
   sandbox.log(candidate.full_name+' · Application '+status,reject?'times':'check')
   sessionStorage.setItem(key,JSON.stringify({status,reason:dialog.querySelector('select')?.value}));sessionStorage.setItem(key+'.flash','1')}
  catch{dialog.close();notify('Enable browser storage to try this demo.');return}
  location.reload()
 }
 dialog.showModal()
}
window.addEventListener('pageshow',e=>{if(e.persisted)location.reload()})
document.addEventListener('DOMContentLoaded',()=>{
 const active=page.startsWith('application-details')?'applications':page
 all('.nav-item').forEach(a=>{
  const here=a.getAttribute('href')===active+'.html'
  a.classList.toggle('active',here)
  if(here)a.setAttribute('aria-current','page')
  if(a.getAttribute('href')==='applications.html' && demoRows.pendingApplications.length && sandbox.read('badge')!=='off'){
    const count=demoRows.pendingApplications.length
    a.insertAdjacentHTML('beforeend','<b class="gw-count" aria-label="'+count+' pending">'+count+'</b>')
  }
 })
 if(one('.login-btn'))one('.login-btn').textContent='Open admin demo'
 if(one('.sidebar')){
  const reset=document.createElement('button');reset.className='gw-reset';reset.textContent='Reset demo'
  reset.onclick=()=>{sandbox.reset()}
  one('.unified-header-right').prepend(reset)
 }
 if(page==='application-details-1'){
  one('.details-header-title').firstChild.textContent=candidate.full_name+' '
  one('.details-app-id').textContent='Application ID: '+appNumber
  const fields=all('.details-field-value')
  fields[0].textContent=candidate.full_name
  fields[1].querySelector('a').textContent=candidate.email
  all('a[href^="mailto:"]').forEach(link=>link.href='mailto:'+candidate.email)
  fields[2].textContent=candidate.phone
  fields[3].textContent=candidate.gender
  fields[4].textContent=fields[8].textContent=candidate.formatted_date
  all('.details-status-badge').forEach(el=>{el.classList.replace('pending',state);el.textContent=candidate.status})
  all('button.details-action-btn').forEach(btn=>{
   btn.removeAttribute('onclick')
   if(!pending)btn.remove()
   else btn.onclick=()=>confirmReview(btn.classList.contains('approve')?'approved':'rejected')
  })
  if(rejected){const note=document.createElement('p');note.textContent='Reason: '+candidate.reason;one('.details-app-id').after(note)}
  if(sessionStorage.getItem(key+'.flash')){if(sandbox.read('alerts')!=='off')notify('Application '+state+' in this tab.');sessionStorage.removeItem(key+'.flash')}
 }

 const {patients,nutritionists,pendingApplications,rejected:declined} = demoRows
 const n=nutritionists.length, p=patients.length, r=declined.length
 if (page==='dashboard') {
   all('.stat-value').forEach((el,i)=>el.textContent=[n+p,p,n,pendingApplications.length][i])
   const list=one('.applications-list')
   if(pendingApplications.length) list.replaceChildren()
   for(const row of pendingApplications) {
     const item=document.createElement('div')
     item.className='application-item'
     item.innerHTML='<div><div class="application-name"></div><div class="application-date"></div></div><a class="review-btn">Review</a>'
     item.querySelector('.application-name').textContent=row.full_name
     item.querySelector('.application-date').textContent='Applied '+row.formatted_date
     item.querySelector('a').href='application-details-1.html?id='+row.id
     list.append(item)
   }
   const feed=one('.activity-list')
   const history=JSON.parse(sandbox.read('history')||'[]').map(event=>typeof event==='string'?['','pen',event]:[event.at,event.icon,event.message])
   feed.replaceChildren()
   for(const [when,icon,message] of [...history,...demoRows.recentActivity].slice(0,50)) {
     const item=document.createElement('div')
     item.className='activity-item'
     if(when) item.dataset.day=new Date(when).toLocaleDateString('sv-SE',{timeZone:'Asia/Kuala_Lumpur'})
     item.dataset.kind=({'user-plus':'registration','file-alt':'application',check:'approved',times:'rejected'})[icon] || 'other'
     item.innerHTML='<div class="activity-icon"><i aria-hidden="true"></i></div><div class="activity-content"><div class="activity-text"></div><div class="activity-time"></div></div>'
     item.querySelector('i').className='fas fa-'+icon
     const palette={check:['#dcfce7','#15803d'],times:['#fee2e2','#b91c1c'],'file-alt':['#fef3c7','#92400e']}
     const colors=palette[icon]
     if(colors) Object.assign(item.firstChild.style,{background:colors[0],color:colors[1]})
     item.querySelector('.activity-text').textContent=message
     item.querySelector('.activity-time').textContent=when ? new Date(when).toLocaleString('en-GB',{
       timeZone:'Asia/Kuala_Lumpur',day:'numeric',month:'short',year:'numeric',
       ...(typeof when==='number'?{hour:'2-digit',minute:'2-digit'}:{})
     }):'This session'
     feed.append(item)
   }
   const range=one('#registration-period')
   const chart=new Chart(one('#registrationChart'),{
     type:'line',data:{labels:[],datasets:[]},
     options:{maintainAspectRatio:false,interaction:{mode:'index',intersect:false},
       plugins:{legend:{position:'bottom',labels:{usePointStyle:true,boxHeight:7,padding:16}}},
       scales:{y:{beginAtZero:true,ticks:{precision:0},grid:{color:'#edf1f6'}},
         x:{grid:{display:false},ticks:{maxRotation:0,autoSkip:true}}}}
   })
   range.onchange=()=>{
     const {labels,counts}=demoBuckets(Number(range.value))
     chart.data.labels=labels
     chart.data.datasets=[['Patients',patients,'#2563eb'],['Nutritionists',nutritionists,'#059669']].map(([label,rows,color])=>({
       label,data:counts(rows),borderColor:color,backgroundColor:color,borderWidth:2.5,pointRadius:3,pointHoverRadius:5,cubicInterpolationMode:'monotone'
     }))
     chart.update()
   }
   range.onchange()
 }
 if(page==='applications' && new URLSearchParams(location.search).get('status')==='pending') {
   one('[data-status="pending"]').click()
 } else if(['patients','applications','nutritionists'].includes(page))handleSearch()
 if(page==='reports'){
   all('.stat-value').forEach((e,i)=>e.textContent=[n,r,p][i])
   all('.summary-list .value').forEach((e,i)=>e.textContent=[n+p,p,n,r][i])
   const role=Chart.getChart('roleChart'),trends=Chart.getChart('trendsChart')
   role.data.labels=['Patients','Approved Nutritionists']
   role.data.datasets[0].data=[p,n]
   role.update()
   const {labels,counts}=demoBuckets(12)
   trends.data.labels=labels
   trends.data.datasets[0].data=counts(nutritionists)
   trends.data.datasets[1].data=counts(declined,'reviewed')
   trends.options.scales.y.ticks.precision=0
   trends.update()
 }

if (page === 'settings') {
  all('.stat-card input[type=checkbox]').forEach((input, i) => {
    const name = ['badge','alerts','timeout'][i]
    input.disabled = false
    input.checked = sandbox.read(name) !== 'off'
    input.onchange = () => {
      sandbox.write(name, input.checked ? 'on' : 'off')
      sandbox.log('Updated demo preferences')
      if (name === 'badge') location.reload()
      else notify('Preference saved in this tab.')
    }
  })
}
if (page === 'reports') {
  const title = one('.page-header-title')
  const button = document.createElement('button')
  button.className = 'btn btn-primary'
  button.innerHTML = '<i class="fas fa-download" aria-hidden="true"></i> Export CSV'
  button.onclick = () => {
    const lines = ['Metric,Count', ...Array.from(all('.stat-value'), el =>
      el.parentElement.querySelector('.stat-label').textContent.trim() + ',' + el.textContent.trim())]
    const link = document.createElement('a')
    link.href = URL.createObjectURL(new Blob([lines.join('\r\n')], {type:'text/csv'}))
    link.download = 'glucowise-demo-summary.csv'
    link.click()
    setTimeout(() => URL.revokeObjectURL(link.href), 1000)
  }
  const print = button.cloneNode()
  print.className = 'btn btn-secondary'
  print.innerHTML = '<i class="fas fa-print" aria-hidden="true"></i> Print Report'
  print.onclick = () => window.print()
  const bar = document.createElement('div')
  bar.className = 'gw-report-actions gw-actions'
  button.id = 'exportToCSV'
  print.id = 'printReport'
  const actions = document.createElement('div')
  actions.className = 'actions-left'
  actions.append(button, print)
  bar.append(actions)
  title.closest('.page-header').after(bar)
}
if (['patients','nutritionists'].includes(page)) {
  const rows = demoRows[page]
  const body = one('#tableBody')
  const header = body.closest('table').querySelector('thead tr')
  header.insertAdjacentHTML('beforeend','<th>Profile</th>')
  function edit(row) {
    const dialog = document.createElement('dialog')
    dialog.className = 'gw-dialog'
    dialog.setAttribute('aria-label', 'Edit demo profile')
    dialog.innerHTML = '<h2>Edit demo profile</h2><p>Use fictional names only. Changes stay in this tab.</p><label>Display name<input maxlength="45" required></label><footer><button>Cancel</button><button class="confirm approved">Save changes</button></footer>'
    const input = dialog.querySelector('input')
    input.value = row.full_name
    dialog.querySelector('button').onclick = () => dialog.close()
    dialog.querySelector('.confirm').onclick = () => {
      const value = input.value.trim()
      if (!/^\p{L}[\p{L} .’-]{0,44}$/u.test(value)) {
        input.setCustomValidity('Start with a letter and use letters, spaces, periods or hyphens.')
        input.reportValidity()
        return
      }
      sandbox.write('profile.' + row.id, value)
      sandbox.log('Updated ' + (page === 'patients' ? 'patient' : 'nutritionist') + ' profile · ' + value)
      row.full_name = value
      dialog.close()
      handleSearch()
      notify('Demo profile updated.')
    }
    input.oninput = () => input.setCustomValidity('')
    dialog.onclose = () => dialog.remove()
    document.body.append(dialog)
    dialog.showModal()
  }
  function addActions() {
    for (const tr of body.rows) {
      if (tr.cells.length === 1 && tr.cells[0].hasAttribute('colspan')) {
        tr.cells[0].colSpan = header.cells.length
        continue
      }
      if (tr.querySelector('.gw-edit') || tr.cells.length < 3) continue
      const row = rows.find(r => Array.from(tr.cells).some(c => c.textContent.trim() === r.email))
      if (!row) continue
      const button = document.createElement('button')
      button.className = 'gw-reset gw-edit'
      button.textContent = 'Edit'
      button.onclick = () => edit(row)
      tr.insertCell().append(button)
    }
  }
  new MutationObserver(addActions).observe(body, {childList:true})
  addActions()
}

})
})()
