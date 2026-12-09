let currentUser = null;
let dashboardVersion = 0;
const dashboard = $('#dashboard');
const dialog = $('#workDialog');
const work = $('#workContent');
const esc = value => escapeHTML(value ?? '—');
const money = value => 'LKR ' + Number(value || 0).toLocaleString('en-LK', {minimumFractionDigits:2, maximumFractionDigits:2});
const btn = (label, action, id='') => `<button type="button" class="btn btn-light" data-action="${action}" data-id="${Number(id)||0}">${label}</button>`;
const field = (label, name, type='text', extra='') => `<label>${label}<input name="${name}" type="${type}" required ${extra}></label>`;
const area = (label,name,max) => `<label>${label}<textarea name="${name}" required maxlength="${max}"></textarea></label>`;
const select = (label,name,options) => `<label>${label}<select name="${name}" required>${options.map(([v,t])=>`<option value="${esc(v)}">${esc(t)}</option>`).join('')}</select></label>`;
const amount = (label,name) => field(label,name,'number','min="0.01" max="9999999999.99" step="0.01"');
function table(rows, columns, actions) {
    if (!rows.length) return '<p class="empty">No records yet.</p>';
    return `<div class="table-scroll"><table><thead><tr>${columns.map(([label])=>`<th>${label}</th>`).join('')}${actions?'<th>Actions</th>':''}</tr></thead><tbody>${rows.map(row=>`<tr>${columns.map(([,key])=>`<td>${typeof key==='function'?esc(key(row)):esc(row[key])}</td>`).join('')}${actions?`<td class="row-actions">${actions(row)}</td>`:''}</tr>`).join('')}</tbody></table></div>`;
}
const panelKeys = {'Account':'account','My projects':'my-projects','My skills':'my-skills','Proposals':'proposals','Assignments':'assignments','Payment history — simulation only':'payments','Reviews':'reviews','Complaints':'complaints','Clients':'clients','Freelancers':'manage-freelancers','Service and skill catalogues':'catalogues','Platform reports':'reports','Complaints (read only)':'complaints'};
const panel = (title, content) => `<section class="dash-panel" data-view="${panelKeys[title]}"><h3>${title}</h3>${content}</section>`;
const workspaceMenus = {
    Client: [['my-projects','My projects'],['proposals','Proposals'],['assignments','Assignments'],['payments','Payments'],['reviews','Reviews'],['complaints','Complaints']],
    Freelancer: [['my-skills','My skills'],['proposals','My proposals'],['assignments','Assignments'],['payments','Payments'],['reviews','Reviews'],['complaints','Complaints']],
    Administrator: [['clients','Clients'],['manage-freelancers','Freelancers'],['complaints','Complaints'],['catalogues','Manage catalogue'],['reports','Reports']],
    Manager: [['reports','Reports']],
    'Support Agent': [['complaints','Complaints']]
};
const publicMenus = [['home','Home'],['projects','Browse projects'],['freelancers','Find freelancers'],['services','Services']];
function workspaceLinks() {
    return currentUser ? [['dashboard','Overview'],...(workspaceMenus[currentUser.role]||[]),['account','My account']] : [];
}
function navGroup(title, links) {
    return `<div class="nav-group"><p>${title}</p>${links.map(([key,label])=>`<a href="#${key}" data-nav="${key}"><span>${label}</span></a>`).join('')}</div>`;
}
function renderNavigation() {
    $('#sideNav').innerHTML=(currentUser?navGroup('Workspace',workspaceLinks()):'')+navGroup('Marketplace',publicMenus);
    $('#accountLabel').textContent=currentUser?currentUser.role:'';
    $('#accountLabel').classList.toggle('hidden',!currentUser);
    $('#homeRegister').classList.toggle('hidden',!!currentUser);
}
function renderView() {
    const menus=[...workspaceLinks(),...publicMenus];
    let key=location.hash.slice(1)|| (currentUser?'dashboard':'home');
    if(!menus.some(([k])=>k===key)) key=currentUser?'dashboard':'home';
    const isPublic=publicMenus.some(([k])=>k===key);
    for(const [k] of publicMenus) $('#'+k).classList.toggle('hidden',k!==key);
    dashboard.classList.toggle('hidden',isPublic);
    dashboard.querySelectorAll('[data-view]').forEach(p=>p.classList.toggle('hidden',p.dataset.view!==key));
    const label=menus.find(([k])=>k===key)[1];
    $('#pageCrumb').textContent=label;
    const heading=$('#workspaceTitle'); if(heading) heading.textContent=key==='dashboard'?'Overview':label;
    document.querySelectorAll('[data-nav]').forEach(a=>{const active=a.dataset.nav===key;a.classList.toggle('active',active);if(active)a.setAttribute('aria-current','page');else a.removeAttribute('aria-current');});
    document.body.classList.remove('menu-open');$('#menuToggle').setAttribute('aria-expanded','false');
    window.scrollTo(0,0);
}
window.addEventListener('hashchange',renderView);
$('#menuToggle').onclick=()=>{const open=document.body.classList.toggle('menu-open');$('#menuToggle').setAttribute('aria-expanded',String(open));};
function overview(profile, summaries) {
    const name=profile.display_name||profile.full_name||profile.registered_name||profile.name||currentUser.email||currentUser.role;
    return `<section data-view="dashboard" class="overview"><div class="welcome"><p class="eyebrow">${esc(currentUser.role.toUpperCase())} WORKSPACE</p><h2>Welcome, ${esc(name)}</h2><p>Manage your account and work using the sections in the sidebar.</p></div>${summaries.length?`<div class="dash-metrics">${summaries.map(([label,value])=>`<div><small>${label}</small><strong>${esc(value)}</strong></div>`).join('')}</div>`:''}<h3>Quick access</h3><div class="home-links">${(workspaceMenus[currentUser.role]||[]).map(([key,label])=>`<a href="#${key}"><strong>${label}</strong><b>Open →</b></a>`).join('')}</div></section>`;
}
function setUser(user) {
    currentUser = user;
    dashboardVersion++;
    dashboard.classList.toggle('hidden', !user);
    $('#dashboardLink').classList.toggle('hidden', !user);
    $('#loginOpen').classList.toggle('hidden', !!user);
    $('#registerOpen').classList.toggle('hidden', !!user);
    $('#logoutBtn').classList.toggle('hidden', !user);
    $('#footerRegister').classList.toggle('hidden', !!user);
    renderNavigation();
    if (user) loadDashboard(); else { dashboard.innerHTML=''; if(dialog.open) dialog.close(); }
    renderView();
}
async function loadDashboard() {
    if (!currentUser) return;
    const version = ++dashboardVersion;
    const role = currentUser.role;
    dashboard.innerHTML=`<h1>Workspace</h1><p>Loading account data…</p>`;
    try {
        const profile=await API.get('profile');
        let summaries=[];
        let html=panel('Account',`<p>${esc(profile.display_name||profile.full_name||profile.registered_name||profile.name)} · ${esc(profile.email)}</p>`);
        if (role==='Client' || role==='Freelancer') {
            const [proposals,assignments,payments,reviews,complaints]=await Promise.all(['proposals','assignments','payments','reviews','complaints'].map(route=>API.get(route)));
            summaries.push(['Proposals',proposals.length],['Assignments',assignments.length],['Complaints',complaints.length]);
            if (role==='Client') {
                const projects=await API.get('my-projects');
                summaries.unshift(['My projects',projects.length]);
                html+=panel('My projects',btn('Publish project','create')+table(projects,[['Project','title'],['Budget',r=>money(r.budget)],['Deadline','deadline'],['Status','status']],r=>btn('Details','details',r.project_id)+btn('Find matches','matches',r.project_id)));
            } else {
                const skills=await API.get('my-skills');
                summaries.unshift(['Skills listed',skills.length]);
                html+=panel('My skills',btn('Add / update skill','skill')+table(skills,[['Skill','skill_name'],['Level','proficiency_level']])+ '<p><a href="#projects">Browse projects to submit proposals</a></p>');
            }
            html+=panel('Proposals',table(proposals,[['Project','title'],['Quote',r=>money(r.quote)],['Days','delivery_days'],['Approach','approach'],['Status','status'],...(role==='Client'?[['Freelancer','display_name']]:[])],role==='Client'?r=>r.status==='Submitted'?btn('Accept','accept',r.proposal_id):'—':null));
            html+=panel('Assignments',table(assignments,[['Project','title'],['Freelancer','display_name'],['Status','status'],['Quote',r=>money(r.quote)],['Balance',r=>money(r.balance_lkr)]],r=> (role==='Client'&&!r.completed_on?btn('Complete','complete',r.assignment_id):'')+(role==='Client'&&Number(r.balance_lkr)>0?btn('Record demo payment','payment',r.assignment_id):'')+(r.completed_on?btn('Review','review',r.assignment_id):'')+btn('Complaint','complaint',r.assignment_id)));
            html+=panel('Payment history — simulation only',table(payments,[['Project','title'],['Amount',r=>money(r.amount)],['Fee',r=>money(r.fee)],['Status','status'],['Date','recorded_on']]));
            html+=panel('Reviews',table(reviews,[['Project','title'],['Direction','direction'],['Rating','rating'],['Comment','comment']]));
            html+=panel('Complaints',table(complaints,[['Project','title'],['Details','details'],['Status','status']]));
        }
        if (role==='Administrator') {
            const data=await API.get('admin-data');
            summaries.push(['Clients',data.clients.length],['Freelancers',data.freelancers.length],['Complaints',data.complaints.length]);
            for(const [key,kind,id,name] of [['clients','client','client_id','email'],['freelancers','freelancer','freelancer_id','display_name']]) {
                html+=panel(key==='clients'?'Clients':'Freelancers',table(data[key],[[key==='clients'?'Email':'Name',name],['Status','account_status']],r=>btn('Change status',kind,r[id])));
            }
            html+=panel('Complaints',table(data.complaints,[['Assignment','assignment_id'],['Details','details'],['Status','status']],r=>btn('Handle','handle',r.complaint_id)));
            html+=panel('Service and skill catalogues',btn('Add service','service')+btn('Add skill','catalogue-skill'));
        }
        if(role==='Administrator'||role==='Manager') {
            const data=await API.get('reports');
            if(role==='Manager') summaries.push(['Projects',data.projects.total],['Clients',data.clients.total],['Freelancers',data.freelancers.total],['Platform revenue',money(data.payments.platform_revenue)]);
            html+=panel('Platform reports',`<div class="dash-metrics">${[['Projects',data.projects.total],['Open',data.projects.open_count],['In progress',data.projects.active_count],['Completed',data.projects.completed_count],['Freelancers',data.freelancers.total],['Clients',data.clients.total],['Gross payments',money(data.payments.gross)],['Platform revenue',money(data.payments.platform_revenue)]].map(([k,v])=>`<div><small>${k}</small><strong>${esc(v)}</strong></div>`).join('')}</div>`+table(data.monthly_revenue,Object.keys(data.monthly_revenue[0]||{}).map(k=>[k.replaceAll('_',' '),k])));
        }
        if(role==='Support Agent') html+=panel('Complaints (read only)',table(await API.get('complaints'),[['Project','title'],['Details','details'],['Status','status']]));
        if(version===dashboardVersion) {dashboard.innerHTML=`<div class="section-heading"><div><p class="eyebrow">${esc(role.toUpperCase())} WORKSPACE</p><h1 id="workspaceTitle">Overview</h1></div>${btn('Refresh','refresh')}</div>${overview(profile,summaries)}${html}`;renderView();}
    } catch(e) { if(version===dashboardVersion) dashboard.innerHTML=`<h2>Dashboard</h2><p class="form-message">${esc(e.message)}</p>${btn('Retry','refresh')}`; }
}
function show(title,content) {
    work.innerHTML=`<h2>${esc(title)}</h2>${content}`;
    if(!dialog.open) dialog.showModal();
}
function form(title, fields, route, base={}, transform=data=>data, method='post') {
    show(title,`<form id="workForm">${fields}<button class="btn btn-dark" type="submit">Save</button><p class="form-message" role="alert"></p></form>`);
    $('#workForm').onsubmit=async e=>{
        e.preventDefault();
        const f=e.currentTarget, submit=f.querySelector('button');
        submit.disabled=true;
        try {
            await API[method](route,{...base,...transform(Object.fromEntries(new FormData(f)))});
            dialog.close();toast('Saved successfully.');await Promise.all([loadDashboard(),loadProjects(),loadFreelancers(),loadServices()]);
        } catch(err) { f.querySelector('.form-message').textContent=err.message; }
        finally { submit.disabled=false; }
    };
}
async function details(id) {
    const p=await API.get('project?id='+id);
    show(p.title,`<p>${esc(p.brief)}</p><p><strong>${money(p.budget)}</strong> · ${esc(p.deadline)} · ${esc(p.status)}</p><h3>Required skills</h3><p>${p.skills.map(k=>esc(k.skill_name)).join(', ')}</p><h3>Requirements</h3><ul>${p.requirements.map(r=>`<li>${esc(r.description)}</li>`).join('')}</ul>${p.status==='Open'&&currentUser?.role==='Freelancer'?btn('Submit proposal','propose',id):''}${!currentUser?'<p>Log in as a freelancer to submit a proposal.</p>':''}`);
}
async function action(name,id) {
    if(name==='refresh') return loadDashboard();
    if(name==='details') return details(id);
    if(name==='create') {
        const [services,skills]=await Promise.all([API.get('services'),API.get('skills')]);
        form('Publish project',field('Title','title','text','maxlength="120"')+area('Brief','brief',1000)+amount('Budget (LKR)','budget')+field('Deadline','deadline','date')+select('Service','service_id',services.map(s=>[s.service_id,s.service_name]))+`<label>Required skills (select one or more)<select name="skill_ids" multiple required size="6">${skills.map(s=>`<option value="${Number(s.skill_id)}">${esc(s.skill_name)}</option>`).join('')}</select></label>`+area('Requirements (one per line, no | character)','requirements',9000),'projects',{},data=>({...data,skill_ids:[...$('#workForm [name=skill_ids]').selectedOptions].map(o=>Number(o.value)),requirements:data.requirements.split('\n').map(s=>s.trim()).filter(Boolean)}));
    } else if(name==='propose') form('Submit proposal',amount('Quote (LKR)','quote')+field('Delivery days','delivery_days','number','min="1" max="65535"')+area('Approach','approach',600),'proposals',{project_id:id});
    else if(name==='matches') {const rows=await API.get('matches?id='+id);show('Skill-based recommendations',table(rows,[['Freelancer','display_name'],['Skills matched',r=>`${r.skills_matched}/${r.skills_required}`],['Hourly rate',r=>r.service_rate_lkr_per_hour==null?'Not listed':money(r.service_rate_lkr_per_hour)],['Rating','avg_rating']]));}
    else if(name==='skill') {const skills=await API.get('skills');form('Add or update skill',select('Skill','skill_id',skills.map(s=>[s.skill_id,s.skill_name]))+select('Proficiency','proficiency_level',['Beginner','Intermediate','Advanced','Expert'].map(x=>[x,x])),'my-skills');}
    else if(name==='accept'||name==='complete') form(name==='accept'?'Accept proposal':'Confirm work completion',`<p>${name==='accept'?'Other submitted proposals will be rejected.':'Confirm only when the agreed work has been delivered.'}</p>`,name==='accept'?'accept-proposal':'complete-assignment',name==='accept'?{proposal_id:id}:{assignment_id:id});
    else if(name==='payment') form('Record simulated payment','<p>No real money is transferred. This is a coursework demonstration.</p>'+amount('Amount (LKR)','amount')+select('Payment method','method',['Bank Transfer','Credit Card','Debit Card','Online Wallet'].map(x=>[x,x])),'payments',{assignment_id:id});
    else if(name==='review') form('Review assignment',select('Rating','rating',[1,2,3,4,5].map(x=>[x,x]))+area('Comment','comment',400),'reviews',{assignment_id:id});
    else if(name==='complaint') form('Raise complaint',area('Details','details',500),'complaints',{assignment_id:id});
    else if(name==='handle') form('Handle complaint',select('Status','status',['Open','Under review','Resolved','Rejected'].map(x=>[x,x])),'handle-complaint',{complaint_id:id});
    else if(name==='client'||name==='freelancer') form('Change account status',select('Status','status',['Active','Suspended','Closed'].map(x=>[x,x])),'account-status',{kind:name,id},data=>data,'put');
    else if(name==='service') form('Add service',field('Service name','service_name','text','maxlength="80"')+area('Description','description',300),'services');
    else if(name==='catalogue-skill') form('Add skill',field('Skill name','skill_name','text','maxlength="60"'),'skills');
}
$('#workClose').onclick=()=>dialog.close();
document.addEventListener('click',async e=>{
    const b=e.target.closest('[data-action],[data-project]');
    if(!b)return;
    b.disabled=true;
    try {await action(b.dataset.action||'details',Number(b.dataset.id||b.dataset.project));}
    catch(err){toast(err.message);}
    finally {b.disabled=false;}
});

renderNavigation();
renderView();
