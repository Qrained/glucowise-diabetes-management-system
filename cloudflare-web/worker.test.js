import test from 'node:test';
import assert from 'node:assert/strict';
import {DatabaseSync} from 'node:sqlite';
import {generateKeyPair, SignJWT} from 'jose';
import {createWorker} from './src/worker.js';

test('private dashboard and readiness', async () => {
  const db = new DatabaseSync(':memory:');
  db.exec(`CREATE TABLE foods(id INTEGER);
    CREATE TABLE users(email TEXT COLLATE NOCASE,role TEXT,application_status TEXT);
    CREATE TABLE nutritionist_applications(application_status TEXT);
    INSERT INTO users VALUES ('admin@example.invalid','admin','approved'),
      ('patient@example.invalid','patient','approved'),('n@example.invalid','nutritionist','pending');
    INSERT INTO nutritionist_applications VALUES ('pending');`);
  const env = {ACCESS_ISSUER:'https://test.cloudflareaccess.com', ACCESS_AUD:'test',
    DB:{prepare:q=>({all:()=>({results:[]}),first:()=>db.prepare(q).get(),bind:x=>({first:()=>db.prepare(q).get(x)})})}};
  const {privateKey, publicKey} = await generateKeyPair('RS256');
  const worker = createWorker(()=>publicKey);
  const sign = (email='admin@example.invalid',aud='test',exp='5m') =>
    new SignJWT({email,type:'app'}).setProtectedHeader({alg:'RS256'}).setSubject('test')
      .setIssuer(env.ACCESS_ISSUER).setAudience(aud).setIssuedAt().setExpirationTime(exp).sign(privateKey);
  const call = (token,path='admin/summary',method='GET',config=env) =>
    worker.fetch(new Request('https://example.invalid/api/'+path,{method,
      headers:token?{'Cf-Access-Jwt-Assertion':token}:{}}),config);
  assert.equal((await call(null,'health')).status,503);
  db.exec('INSERT INTO foods VALUES (1)');
  assert.equal((await call(null,'health')).status,200);
  assert.equal((await call(null,'unknown')).status,404);
  assert.equal((await call(null,'admin/summary','POST')).status,405);
  assert.equal((await call(null,undefined,'GET',{})).status,503);
  for (const token of [null,'bad',await sign(undefined,'other'),await sign(undefined,'test',1)])
    assert.equal((await call(token)).status,401);
  assert.equal((await call(await sign('patient@example.invalid'))).status,403);
  const token = await sign();
  const result = await call(token);
  assert.equal(result.headers.get('Cache-Control'),'no-store');
  assert.deepEqual(await result.json(),{patients:1,nutritionists:0,pendingApplications:1,totalUsers:1});
  const page = (token) => worker.fetch(new Request('https://example.invalid/dashboard',
    {headers:token ? {'Cf-Access-Jwt-Assertion':token} : {}}),env);
  assert.equal((await page()).status,401);
  assert.equal((await page(await sign('patient@example.invalid'))).status,403);
  env.DB.batch = async () => [{results:[{action_type:'registration',description:'<script>test</script>'}]},{results:[]},{results:[]}];
  const response = await page(token);
  assert.equal(response.status,200);
  const html = await response.text();
  assert.match(html,/&lt;script&gt;test/);
  assert.doesNotMatch(html,/Demo Applicant|demo.js|{{/);
  assert.match(html,/No pending applications/);
  assert.doesNotMatch(html,/<dialog|showModal/);
  for (const route of ['patients','nutritionists','applications','reports','settings']) {
    const url = 'https://example.invalid/' + route;
    assert.equal((await worker.fetch(new Request(url),env)).status,401);
    const screen = await worker.fetch(new Request(url,{headers:{'Cf-Access-Jwt-Assertion':token}}),env);
    assert.equal(screen.status,200);
    const markup = await screen.text();
    assert.ok(markup.includes('href="/'+route+'" class="nav-item active"'));
    assert.doesNotMatch(markup,/<dialog|demo\.js|showModal|undefined yet/);
  }
  db.exec("UPDATE users SET application_status='pending' WHERE role='admin'");
  assert.equal((await call(token)).status,403);
  db.close();
});
