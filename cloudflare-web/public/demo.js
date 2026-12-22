const demoRows={"applications": [{"id": 1, "full_name": "Demo Applicant", "gender": "Female", "email": "demo1@example.invalid", "phone": "Demo 1", "created_at": "2026-12-01", "status": "Pending", "application_status": "pending", "qualification": "BSc Nutrition", "specializations": "Nutrition education", "about": "Sample profile for the GlucoWise portfolio."}, {"id": 2, "full_name": "Demo Coach", "gender": "Male", "email": "demo2@example.invalid", "phone": "Demo 2", "created_at": "2026-12-02", "status": "Approved", "application_status": "approved", "qualification": "BSc Nutrition", "specializations": "Nutrition education", "about": "Sample profile for the GlucoWise portfolio."}, {"id": 3, "full_name": "Demo Rejected", "gender": "Female", "email": "demo3@example.invalid", "phone": "Demo 3", "created_at": "2026-12-03", "status": "Rejected", "application_status": "rejected", "qualification": "BSc Nutrition", "specializations": "Nutrition education", "about": "Sample profile for the GlucoWise portfolio."}], "patients": [{"id": 4, "full_name": "Demo Patient", "gender": "Male", "email": "demo4@example.invalid", "phone": "Demo 4", "created_at": "2026-12-04", "status": "Approved", "application_status": "approved", "qualification": "BSc Nutrition", "specializations": "Nutrition education", "about": "Sample profile for the GlucoWise portfolio."}], "nutritionists": [{"id": 2, "full_name": "Demo Coach", "gender": "Male", "email": "demo2@example.invalid", "phone": "Demo 2", "created_at": "2026-12-02", "status": "Approved", "application_status": "approved", "qualification": "BSc Nutrition", "specializations": "Nutrition education", "about": "Sample profile for the GlucoWise portfolio."}], "pendingApplications": [{"id": 1, "full_name": "Demo Applicant", "gender": "Female", "email": "demo1@example.invalid", "phone": "Demo 1", "created_at": "2026-12-01", "status": "Pending", "application_status": "pending", "qualification": "BSc Nutrition", "specializations": "Nutrition education", "about": "Sample profile for the GlucoWise portfolio."}], "recentActivity": [{"icon": "fas fa-user-plus", "description": "Demo Applicant submitted an application", "time": "Dec 1, 2026"}]};
document.addEventListener('submit',e=>{
 e.preventDefault();e.stopImmediatePropagation()
 location.href=location.pathname.includes('forgot-password')?'reset-password.html':location.pathname.includes('reset-password')?'index.html':'dashboard.html'
},true)
window.fetch=async path=>{
 const url=new URL(path,location.href),q=url.searchParams
 const items=demoRows[url.pathname.match(/search-(\w+)/)?.[1]]
 if(!items)return Response.json({success:false,error:'Read-only demo'})
 const rows=items.filter(r=>['full_name','email','phone','qualification'].some(k=>r[k].toLowerCase().includes((q.get('search')||'').toLowerCase()))&&(!q.get('gender')||q.get('gender')==='all'||r.gender.toLowerCase()===q.get('gender').toLowerCase())&&(!q.get('date_from')||r.created_at>=q.get('date_from'))&&(!q.get('date_to')||r.created_at<=q.get('date_to')))
 const data=rows.filter(r=>!q.get('status')||q.get('status')==='all'||q.get('status')===r.application_status)
 const counts={total:rows.length}
 for(const r of rows)counts[r.application_status]=(counts[r.application_status]||0)+1
 return Response.json({success:true,data,counts,count:data.length})
}
document.addEventListener('click',e=>{if(e.target.closest('a[href^=mailto],a[href^=tel]')){e.preventDefault();alert('Demo only. Contact disabled.')}},true)
;(()=>{
const key='gw.demo.review.v1', page=location.pathname.split('/').pop().replace('.html','')
let decision={}
try{decision=JSON.parse(sessionStorage.getItem(key)||'{}')}catch{}
const state=['approved','rejected'].includes(decision?.status)?decision.status:'pending'
const pending=state==='pending', approved=state==='approved', rejected=state==='rejected'
const candidate=demoRows.applications[0]
candidate.application_status=state
candidate.status=state[0].toUpperCase()+state.slice(1)
if(approved)demoRows.nutritionists.push(candidate)
const one=s=>document.querySelector(s),all=s=>document.querySelectorAll(s)
function notify(text){
 const toast=document.createElement('div');toast.className='gw-toast';toast.role='status';toast.textContent=text
 document.body.append(toast);setTimeout(()=>toast.remove(),3500)
}
function confirmReview(status){
 const reject=status==='rejected', verb=reject?'Reject':'Approve'
 const dialog=document.createElement('dialog')
 dialog.className='gw-dialog';dialog.setAttribute('aria-labelledby','review-title')
 dialog.innerHTML='<h2 id="review-title">'+verb+' this application?</h2><p>Demo Applicant · #APP00001</p><p>'+(reject?'The application will move to Rejected.':'The applicant will appear in Nutritionists.')+' Only this demo tab will change.</p>'+(reject?'<label>Reason for rejection<select><option>Missing documents</option><option>Incomplete profile</option><option>Qualification needs verification</option></select></label>':'')+'<footer><button autofocus>Cancel</button><button class="confirm '+status+'">'+verb+' application</button></footer>'
 document.body.append(dialog)
 dialog.onclose=()=>dialog.remove()
 dialog.querySelector('button').onclick=()=>dialog.close()
 dialog.querySelector('.confirm').onclick=()=>{
  try{sessionStorage.setItem(key,JSON.stringify({status,reason:dialog.querySelector('select')?.value}));sessionStorage.setItem(key+'.flash','1')}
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
  if(a.getAttribute('href')==='applications.html'&&pending)a.insertAdjacentHTML('beforeend','<b class="gw-count" aria-label="1 pending">1</b>')
 })
 if(one('.login-btn'))one('.login-btn').textContent='Open admin demo'
 if(!pending&&one('.sidebar')){
  const reset=document.createElement('button');reset.className='gw-reset';reset.textContent='Reset demo'
  reset.onclick=()=>{sessionStorage.removeItem(key);location.reload()}
  one('.unified-header-right').prepend(reset)
 }
 if(page==='application-details-1'){
  all('.details-status-badge').forEach(el=>{el.classList.replace('pending',state);el.textContent=candidate.status})
  all('button.details-action-btn').forEach(btn=>{
   btn.removeAttribute('onclick')
   if(!pending)btn.remove()
   else btn.onclick=()=>confirmReview(btn.classList.contains('approve')?'approved':'rejected')
  })
  if(rejected){const note=document.createElement('p');note.textContent='Reason: '+decision.reason;one('.details-app-id').after(note)}
  if(sessionStorage.getItem(key+'.flash')){notify('Application '+state+' in this tab.');sessionStorage.removeItem(key+'.flash')}
 }
 if(page==='dashboard'){
  if(pending)one('.applications-list').innerHTML='<div class="application-item"><div><div class="application-name">Demo Applicant</div><div class="application-date">Applied Dec 1, 2026</div></div><a href="application-details-1.html" class="review-btn">Review</a></div>'
  else{one('.activity-text').textContent='Demo Applicant · '+candidate.status;one('.activity-time').textContent='This demo session'}
  if(approved){all('.stat-value')[0].textContent=3;all('.stat-value')[2].textContent=2}
 }
 if(['applications','nutritionists'].includes(page))handleSearch()
 if(page==='reports'&&!pending){
  const n=approved?2:1,r=rejected?2:1
  all('.stat-value').forEach((e,i)=>e.textContent=[n,r,1][i])
  all('.summary-list .value').forEach((e,i)=>e.textContent=[n+1,1,n,r][i])
  const role=Chart.getChart('roleChart'),trends=Chart.getChart('trendsChart')
  role.data.datasets[0].data[1]=n;role.update()
  trends.data.datasets[approved?0:1].data[11]=2;trends.update()
 }
})
})()
