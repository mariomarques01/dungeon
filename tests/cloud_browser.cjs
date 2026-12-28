// Cloud save in the browser, against a server simulated by the test.
// The build must have been exported with url https://demo.supabase.co and the key sb_publishable_demo in cloud.json.
const {chromium}=require('playwright-core');
const assert=require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||'/usr/bin/chromium',args:['--no-sandbox','--enable-unsafe-swiftshader']});
 let row=null;const seen=[];
 const serve=async route=>{
  const request=route.request(),url=new URL(request.url()),method=request.method();
  const headers={'access-control-allow-origin':'*','access-control-allow-headers':'*','access-control-allow-methods':'*'};
  if(method==='OPTIONS')return route.fulfill({status:204,headers});
  seen.push(method+' '+url.pathname);
  assert.equal(await request.headerValue('apikey'),'sb_publishable_demo');
  const body=request.postData()?JSON.parse(request.postData()):{};
  const answer=(status,data)=>route.fulfill({status,headers,contentType:'application/json',body:data===null?'':JSON.stringify(data)});
  if(url.pathname.endsWith('/otp'))return answer(200,{});
  if(url.pathname.endsWith('/verify'))return body.token==='123456'?answer(200,{access_token:'a',refresh_token:'r',expires_in:3600,user:{id:'u1',email:body.email}}):answer(403,{});
  if(url.pathname.endsWith('/logout'))return answer(204,null);
  assert.equal(await request.headerValue('authorization'),'Bearer a');
  if(url.pathname.endsWith('/delete_account')){row=null;return answer(204,null);}
  if(method==='GET')return answer(200,row?[row]:[]);
  if(method==='POST'){row={profile:body.profile,revision:1,updated_at:'2026-01-01'};return answer(201,[{revision:1}]);}
  if(url.searchParams.get('revision')!=='eq.'+row.revision)return answer(200,[]);
  row={...row,profile:body.profile,revision:row.revision+1};return answer(200,[{revision:row.revision}]);
 };
 const device=async(options)=>{
  const context=await browser.newContext(options);
  await context.route('https://demo.supabase.co/**',serve);
  const page=await context.newPage();
  const url=new URL(process.env.DUNGEON_URL||'http://localhost:8766/godot/');url.searchParams.set('qa','1');
  await page.goto(url.href);
  await page.waitForFunction(()=>window.__dungeonState?.screen==='home');
  const tap=async id=>{
   await page.waitForFunction(id=>window.__dungeonState.buttons.some(b=>b.id===id),id);
   const p=await page.evaluate(id=>{const s=window.__dungeonState,r=s.buttons.find(b=>b.id===id).rect;return {x:s.transform.x+(r.x+r.w/2)*s.transform.scale,y:s.transform.y+(r.y+r.h/2)*s.transform.scale};},id);
   await (options.hasTouch?page.touchscreen.tap(p.x,p.y):page.mouse.click(p.x,p.y));
  };
  return {page,tap};
 };
 const click=(page,id)=>page.click(`#dungeon-dialog button[data-id=${id}]`);
 const title=(page,text)=>page.waitForFunction(t=>document.querySelector('#dungeon-dialog h2')?.textContent===t,text);
 const enter=async({page,tap})=>{
  await tap('settings');await tap('cloud');await title(page,'Salvar na nuvem');
  await page.fill('#dungeon-dialog-field','ana@example.com');await click(page,'send');
  await title(page,'Digite o código');await page.fill('#dungeon-dialog-field','000000');await click(page,'enter');
  await page.waitForFunction(()=>/errado/.test(document.querySelector('#dungeon-dialog [role=status]').textContent));
  await page.fill('#dungeon-dialog-field','123456');await page.keyboard.press('Enter');
 };
 const shot=async(page,name)=>{if(process.env.SCREENSHOT_DIR)await page.screenshot({path:process.env.SCREENSHOT_DIR+'/'+name+'.png'});};
 try{
  const phone=await device({viewport:{width:390,height:844},hasTouch:true,isMobile:true});
  await enter(phone);await title(phone.page,'Progresso na nuvem');
  assert(row&&row.revision===1&&row.profile.deck.length===30,'Entering must upload the profile');
  await shot(phone.page,'cloud_account');
  // Progress made on another device, with this one still untouched since the last sync.
  row={...row,profile:{...row.profile,coins:777,wins:4},revision:2};
  await click(phone.page,'sync');await phone.page.waitForFunction(()=>/dia/.test(document.querySelector('#dungeon-dialog [role=status]').textContent));
  assert.equal(await phone.page.evaluate(()=>JSON.parse(localStorage.getItem('dungeon_tavern_v3')).coins),777);
  // A computer that already has its own progress must ask.
  const desk=await device({viewport:{width:1280,height:720}});
  await desk.page.evaluate(()=>{const p=JSON.parse(localStorage.getItem('dungeon_tavern_v3'));p.coins=50;p.wins=1;localStorage.setItem('dungeon_tavern_v3',JSON.stringify(p));});
  await desk.page.reload();await desk.page.waitForFunction(()=>window.__dungeonState?.screen==='home');
  await enter(desk);await title(desk.page,'Qual progresso você quer manter?');
  const words=await desk.page.textContent('#dungeon-dialog p');
  assert(/50 moedas/.test(words)&&/777 moedas/.test(words));
  await shot(desk.page,'cloud_conflict');
  await click(desk.page,'keep_cloud');await title(desk.page,'Progresso na nuvem');
  assert.equal(await desk.page.evaluate(()=>JSON.parse(localStorage.getItem('dungeon_tavern_v3')).coins),777);
  await click(desk.page,'ask_delete');await click(desk.page,'delete');await title(desk.page,'Salvar na nuvem');
  assert.equal(row,null);assert.equal(await desk.page.evaluate(()=>localStorage.getItem('dungeon_cloud_v1')),null);
  await click(desk.page,'close');
  await desk.tap('credits');await desk.tap('licenses');await title(desk.page,'Licenças');
  assert(/leohpaz/.test(await desk.page.inputValue('#dungeon-dialog textarea')));
  console.log('Cloud save passed: '+seen.length+' requests');
 }finally{await browser.close();}
})().catch(error=>{console.error(error);process.exit(1);});
