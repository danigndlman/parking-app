// Renders the 3D car in every colour to transparent pictures for the app.
// Usage: node render-car.js <page address> <output folder>
const {chromium}=require('/opt/node22/lib/node_modules/playwright'),fs=require('fs');
(async()=>{const [,,url,out]=process.argv,b=await chromium.launch({executablePath:'/usr/bin/google-chrome',args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage();p.on('pageerror',e=>console.log(e.message));await p.goto(url);await p.waitForFunction(()=>window.ok);
const save=async(n,k,c,w,h)=>fs.writeFileSync(`${out}/${n}.png`,Buffer.from((await p.evaluate(a=>shot(...a),[k,c,w,h])).split(',')[1],'base64'));
for(const c of['sun','coral','mint','sky','pearl']){await save('car-rear-'+c,'rear',c,700,700);await save('car-top-'+c,'top',c,600,900);await save('stage-'+c,'side',c,1290,1000)}
await save('kerb-day','scene-day','sun',1290,1000);await save('kerb-night','scene-night','sun',1290,1000);await b.close()})()
