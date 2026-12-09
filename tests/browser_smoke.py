"""Browser smoke test with mocked API responses, not a database integration test."""
from pathlib import Path
from playwright.sync_api import sync_playwright
import os
from urllib.parse import parse_qs,urlparse
import json
root=Path(__file__).resolve().parents[1]
url='https://workroom.test/frontend/'
state={'role':None,'requests':[]}
project={'project_id':1,'title':'Test project','brief':'Test brief','budget':'1000','deadline':'2027-01-01','status':'Open','service_name':'Vision','skills':[{'skill_name':'Python'}],'requirements':[{'description':'Deliver test'}]}
def route(r):
    q=parse_qs(urlparse(r.request.url).query); name=q['route'][0]; method=r.request.method
    state['requests'].append((name,method,r.request.post_data))
    user={'role':state['role'],'auth_id':1,'client_id':1,'freelancer_id':1}
    data={'csrf':{'csrf':'test'},'projects':[project],'project':project,'freelancers':[],'services':[{'service_id':1,'service_name':'Vision'}],'skills':[{'skill_id':1,'skill_name':'Python'}],'profile':{'email':'test@example.com','full_name':'Test user'},'my-projects':[project],'proposals':[{'proposal_id':1,'title':'Test project','status':'Submitted','quote':1000,'delivery_days':3}],'assignments':[{'assignment_id':1,'title':'Test project','status':'In progress','quote':1000,'balance_lkr':1000}], 'payments':[],'reviews':[],'complaints':[],'my-skills':[],'matches':[],'admin-data':{'clients':[],'freelancers':[],'complaints':[]},'reports':{'projects':{'total':1,'open_count':1,'active_count':0,'completed_count':0},'clients':{'total':1},'freelancers':{'total':1},'payments':{'gross':0,'platform_revenue':0},'monthly_revenue':[]}}.get(name,{})
    code=200
    if name=='me':
        if not state['role']: code=401;data=None
        else:data={'user':user,'csrf':'test'}
    if name=='login':state['role']='Client';user['role']='Client';data={'user':user,'csrf':'test'}
    if name=='logout':state['role']=None
    r.fulfill(status=code,content_type='application/json',body=json.dumps({'success':code==200,'message':'Mock response','data':data}))
with sync_playwright() as p:
    browser=p.chromium.launch(executable_path=os.environ.get('CHROMIUM_PATH') or None,args=['--no-sandbox'])
    page=browser.new_page(viewport={'width':1280,'height':900}); errors=[];page.on('pageerror',lambda e:errors.append(str(e)))
    def static(r):
        path=urlparse(r.request.url).path.lstrip('/')
        if path.endswith('/'):path+='index.html'
        file=root/path
        mime={'.html':'text/html','.js':'application/javascript','.css':'text/css'}.get(file.suffix,'text/plain')
        if file.is_file():r.fulfill(status=200,content_type=mime,body=file.read_bytes())
        else:r.fulfill(status=404,body='Not found')
    page.route('**/*',static)
    page.route('**/backend/api/index.php?*',route)
    page.goto(url);page.locator('[data-project]').wait_for();page.locator('#loginOpen').click()
    page.locator('[name=email]').fill('test@example.com');page.locator('[name=password]').fill('Password123');assert page.locator('#authForm').evaluate('(f)=>f.checkValidity()');page.locator('#authSubmit').click();page.get_by_role('heading',name='My projects').wait_for();print('PASS login form and client dashboard')
    page.get_by_role('button',name='Publish project').click();f=page.locator('#workForm');f.locator('[name=title]').fill('New project');f.locator('[name=brief]').fill('Brief');f.locator('[name=budget]').fill('1000');f.locator('[name=deadline]').fill('2027-01-01');f.locator('[name=skill_ids]').select_option('1');f.locator('[name=requirements]').fill('Requirement one\nRequirement two');f.get_by_role('button',name='Save').click();page.locator('#workDialog').wait_for(state='hidden');assert any(n=='projects' and m=='POST' and json.loads(d)['requirements']==['Requirement one','Requirement two'] for n,m,d in state['requests']);print('PASS project form payload')
    page.reload();page.get_by_role('heading',name='My projects').wait_for();print('PASS session restoration')
    state['role']='Freelancer';page.reload();page.get_by_role('heading',name='My skills').wait_for();page.locator('[data-project]').first.click();page.get_by_role('button',name='Submit proposal').click();f=page.locator('#workForm');f.locator('[name=quote]').fill('800');f.locator('[name=delivery_days]').fill('4');f.locator('[name=approach]').fill('Test approach');f.get_by_role('button',name='Save').click();page.locator('#workDialog').wait_for(state='hidden');assert any(n=='proposals' and m=='POST' for n,m,d in state['requests']);print('PASS freelancer proposal form')
    state['role']='Administrator';page.reload();page.get_by_role('heading',name='Platform reports').wait_for();page.get_by_role('button',name='Add skill',exact=True).click();page.locator('#workForm [name=skill_name]').fill('Test skill');page.locator('#workForm button').click();page.locator('#workDialog').wait_for(state='hidden');assert any(n=='skills' and m=='POST' for n,m,d in state['requests']);print('PASS administrator dashboard and catalogue form')
    state['role']='Manager';page.reload();page.get_by_role('heading',name='Platform reports').wait_for();print('PASS manager reporting')
    page.locator('#logoutBtn').click();page.locator('#dashboard').wait_for(state='hidden');print('PASS logout')
    assert not errors,errors;print('PASS no uncaught browser errors')
    browser.close()
