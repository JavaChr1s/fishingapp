import { test } from 'node:test';
import assert from 'node:assert/strict';
import worker, { mergeLive, mergeCached, nameSimilar, parseOverpass, takeBudget, monthlyBudget, osmCellKey, haversineKm, isPond, overpassQuery } from '../src/index.js';

class MemKV {
  constructor() { this.m = new Map(); this.puts = []; }
  async get(k, type) { const v = this.m.get(k); if (v === undefined) return null; return type === 'json' ? JSON.parse(v) : v; }
  async put(k, v, opts) { this.m.set(k, v); this.puts.push({ k, opts }); }
}

const overpass = { elements: [
  { type: 'node', id: 1, lat: 51.20, lon: 7.10, tags: { name: 'Forellenhof Müller', 'addr:street': 'Teichweg', 'addr:housenumber': '3', 'addr:postcode': '42000', 'addr:city': 'Wuppertal' } },
  { type: 'way', id: 2, center: { lat: 51.30, lon: 7.20 }, tags: { name: 'Angelpark Sonnensee', leisure: 'fishing' } },
  { type: 'node', id: 3, lat: 51.25, lon: 7.15, tags: {} },
] };
const google = { places: [
  { id: 'g1', displayName: { text: 'Forellenhof Müller GbR' }, location: { latitude: 51.2005, longitude: 7.1004 }, rating: 4.6, userRatingCount: 212, googleMapsUri: 'https://maps.google.com/?cid=1' },
  { id: 'g2', displayName: { text: 'Forellenteich am Wald' }, location: { latitude: 51.10, longitude: 7.05 }, rating: 3.9, userRatingCount: 40 },
] };

function env(extra = {}) {
  const calls = [];
  return {
    calls,
    APP_TOKEN: 'secret',
    GOOGLE_PLACES_KEY: 'key',
    PONDS_KV: new MemKV(),
    __fetch: async (url, init) => {
      calls.push(url);
      const body = url.includes('overpass') ? overpass : google;
      return new Response(JSON.stringify(body), { status: 200 });
    },
    ...extra,
  };
}
const googleCalls = (e) => e.calls.filter((u) => u.includes('googleapis'));
const req = (q, token = 'secret') => new Request(`https://w.example/v1/ponds?${q}`, { headers: { 'X-Kescher-Token': token, 'X-Kescher-Device': 'dev1' } });

test('rejects missing token', async () => {
  const res = await worker.fetch(req('lat=51&lng=7', 'nope'), env());
  assert.equal(res.status, 401);
});

test('merges OSM names with live Google ratings and sorts by distance', async () => {
  const e = env();
  const res = await worker.fetch(req('lat=51.2&lng=7.1&radius_km=25&ratings=1'), e);
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(body.ratings, 'live');
  assert.equal(body.places[0].name, 'Forellenhof Müller');
  assert.equal(body.places[0].rating, 4.6);
  assert.equal(body.places[0].placeId, 'g1');
  assert.equal(body.places[0].address, 'Teichweg 3, 42000 Wuppertal');
  assert.ok(body.places.some((p) => p.source === 'google' && p.placeId === 'g2'));
  assert.ok(body.places.some((p) => p.source === 'osm' && p.name === 'Angelpark Sonnensee'));
  for (let i = 1; i < body.places.length; i++) assert.ok(body.places[i - 1].distanceKm <= body.places[i].distanceKm);
});

test('stores only place_id, coordinates (≤ 30 days) and OSM mapping, never Google names or ratings', async () => {
  const e = env();
  await worker.fetch(req('lat=51.2&lng=7.1&ratings=1'), e);
  for (const [k, v] of e.PONDS_KV.m) {
    assert.ok(!v.includes('4.6') && !v.includes('GbR') && !v.includes('Wald') && !v.includes('212'), `KV ${k} enthält Google-Inhalte: ${v}`);
  }
  const cell = e.PONDS_KV.puts.find((p) => p.k.startsWith('g:v1'));
  assert.ok(cell, 'Google-IDs werden je Kachel gecacht');
  assert.ok(cell.opts.expirationTtl <= 30 * 24 * 3600);
  assert.equal(e.PONDS_KV.m.get('map:v1:node/1'), 'g1');
});

test('free users: discovery once per cell, then cached ids without ratings', async () => {
  const e = env();
  const r1 = await (await worker.fetch(req('lat=51.2&lng=7.1&ratings=0'), e)).json();
  const r2 = await (await worker.fetch(req('lat=51.21&lng=7.11&ratings=0'), e)).json();
  assert.equal(googleCalls(e).length, 1, 'nur ein Entdecken-Abruf');
  for (const r of [r1, r2]) {
    assert.equal(r.ratings, 'skipped');
    const mueller = r.places.find((p) => p.placeId === 'g1');
    assert.equal(mueller.name, 'Forellenhof Müller');
    assert.equal(mueller.rating, null);
    const googleOnly = r.places.find((p) => p.placeId === 'g2');
    assert.equal(googleOnly.name, null, 'Google-Namen gehen nicht an Gratisnutzer');
  }
});

test('OSM results are cached per cell', async () => {
  const e = env();
  await worker.fetch(req('lat=51.2&lng=7.1&ratings=0'), e);
  await worker.fetch(req('lat=51.21&lng=7.11&ratings=0'), e);
  assert.equal(e.calls.filter((u) => u.includes('overpass')).length, 1);
});

test('monthly budget stops Google calls but still returns OSM ponds', async () => {
  const e = env({ MONTHLY_GOOGLE_BUDGET: '2' });
  await worker.fetch(req('lat=51.2&lng=7.1&ratings=1'), e);
  await worker.fetch(req('lat=51.2&lng=7.1&ratings=1'), e);
  const res = await worker.fetch(req('lat=51.2&lng=7.1&ratings=1'), e);
  const body = await res.json();
  assert.equal(body.ratings, 'budget');
  assert.equal(googleCalls(e).length, 2);
  assert.ok(body.places.length >= 3, 'gecachte Teiche kommen weiter');
  assert.equal(body.places[0].rating, null);
  assert.equal(body.places[0].placeId, 'g1');
});

test('device daily limit', async () => {
  const kv = new MemKV();
  const e = { PONDS_KV: kv, DEVICE_DAILY_LIMIT: '1' };
  const now = new Date('2026-12-15T10:00:00Z');
  assert.equal((await takeBudget(e, 'a', now)).ok, true);
  assert.equal((await takeBudget({ PONDS_KV: kv, DISCOVERY_BUDGET: '0' }, 'z', now, 'disc')).reason, 'budget');
  assert.equal((await takeBudget(e, 'a', now)).reason, 'device_limit');
  assert.equal((await takeBudget(e, 'b', now)).ok, true);
});

test('helpers', () => {
  assert.ok(nameSimilar('Forellenhof Müller', 'Forellenhof Müller GbR'));
  assert.ok(!nameSimilar('Angelpark Sonnensee', 'Forellenhof Müller'));
  assert.equal(parseOverpass(overpass).length, 2);
  assert.equal(osmCellKey(51.23, 7.14, 20), 'osm:v1:51.2:7.1:25');
  assert.ok(Math.abs(haversineKm(51, 7, 52, 7) - 111.2) < 0.5);
  const m = mergeLive([{ osmId: 'n/1', name: 'X Teich', lat: 51, lng: 7 }], [{ placeId: 'p', name: 'Ganz anders', lat: 51.0003, lng: 7, rating: 4 }]);
  assert.equal(m.length, 1, 'sehr nah (<80 m) wird auch ohne Namensgleichheit verknüpft');
  const c = mergeCached([{ osmId: 'n/1', name: 'X Teich', lat: 51, lng: 7 }], [{ placeId: 'p', lat: 51.01, lng: 7 }], new Map([['n/1', 'p']]));
  assert.equal(c.length, 1, 'gelernte Zuordnung verknüpft auch bei größerem Abstand');
  assert.equal(c[0].placeId, 'p');
});

test('reports why Google refused the key, without leaking it', async () => {
  const e = env({
    __fetch: async (url) => {
      if (url.includes('overpass')) return new Response(JSON.stringify(overpass), { status: 200 });
      return new Response(JSON.stringify({ error: { code: 403, status: 'PERMISSION_DENIED', details: [{ reason: 'SERVICE_DISABLED' }] } }), { status: 403 });
    },
  });
  const res = await worker.fetch(req('lat=51.2&lng=7.1&ratings=1'), e);
  const text = await res.text();
  const body = JSON.parse(text);
  assert.equal(body.ratings, 'error');
  assert.equal(body.googleError.status, 403);
  assert.equal(body.googleError.reason, 'SERVICE_DISABLED');
  assert.equal(body.osm, 'ok');
  assert.ok(!text.includes('"key"') && !text.includes(e.GOOGLE_PLACES_KEY + '"'));
  assert.equal(body.places.length, 2, 'OSM-Teiche kommen trotzdem');
});

test('falls back to the next Overpass server and does not cache a failure', async () => {
  const seen = [];
  const e = env({
    __fetch: async (url) => {
      seen.push(url);
      if (url.includes('openstreetmap.fr')) return new Response('busy', { status: 429 });
      if (url.includes('overpass')) return new Response(JSON.stringify(overpass), { status: 200 });
      return new Response(JSON.stringify(google), { status: 200 });
    },
  });
  const body = await (await worker.fetch(req('lat=51.2&lng=7.1&ratings=0'), e)).json();
  assert.equal(body.osm, 'ok');
  assert.equal(seen.filter((u) => u.includes('overpass')).length, 2);

  const down = env({ __fetch: async (url) => (url.includes('overpass') ? new Response('x', { status: 504 }) : new Response(JSON.stringify(google), { status: 200 })) });
  const b2 = await (await worker.fetch(req('lat=51.2&lng=7.1&ratings=0'), down)).json();
  assert.equal(b2.osm, 'error');
  assert.equal(b2.osmErrors.length, 3);
  assert.match(b2.osmErrors[0], /overpass\.openstreetmap\.fr: 504/);
  assert.ok(![...down.PONDS_KV.m.keys()].some((k) => k.startsWith('osm:')));
});

test('treats Overpass error pages and timeouts with status 200 as failures', async () => {
  const html = '<?xml version="1.0"?><html><body><p>Error: runtime error: open64: 2 No such file or directory</p></body></html>';
  const timedOut = { elements: [], remark: 'runtime error: Query timed out in "query" at line 3 after 33 seconds.' };
  const e = env({
    __fetch: async (url) => {
      if (url.includes('openstreetmap.fr')) return new Response(html, { status: 200 });
      if (url.includes('private.coffee')) return new Response(JSON.stringify(timedOut), { status: 200 });
      if (url.includes('overpass')) return new Response(JSON.stringify(overpass), { status: 200 });
      return new Response(JSON.stringify(google), { status: 200 });
    },
  });
  const body = await (await worker.fetch(req('lat=51.2&lng=7.1&ratings=0'), e)).json();
  assert.equal(body.osm, 'ok');
  assert.ok(body.places.some((p) => p.name === 'Forellenhof Müller'));
});

test('an empty but valid OSM answer is cached only for a few hours', async () => {
  const e = env({ __fetch: async (url) => new Response(JSON.stringify(url.includes('overpass') ? { elements: [] } : { places: [] }), { status: 200 }) });
  const body = await (await worker.fetch(req('lat=51.2&lng=7.1&ratings=0'), e)).json();
  assert.equal(body.osm, 'ok');
  const put = e.PONDS_KV.puts.find((x) => x.k.startsWith('osm:'));
  assert.equal(put.opts.expirationTtl, 6 * 3600);
});

test('keeps fishing ponds, drops pizzerias, churches and club waters', () => {
  assert.ok(isPond({ name: 'Forellenhof Kiefer', amenity: 'restaurant' }));
  assert.ok(isPond({ name: 'Angelpark Schermbeck', leisure: 'fishing' }));
  assert.ok(isPond({ name: 'Latumer See', leisure: 'fishing' }));
  assert.ok(isPond({ name: 'Forellenzucht Kopp', landuse: 'aquaculture' }));
  assert.ok(!isPond({ name: 'Pizzeria Da Angelo', amenity: 'restaurant' }));
  assert.ok(!isPond({ name: 'Cafeteria im evangelischen Krankenhaus', amenity: 'cafe' }));
  assert.ok(!isPond({ name: 'Angelsportverein Wetter e.V.', leisure: 'fishing' }));
  assert.ok(!isPond({ name: 'ASV Gut Fang', leisure: 'fishing' }));
  assert.ok(!isPond({ name: 'Teichwirtschaft Meier', landuse: 'aquaculture' }));
  const q = overpassQuery(51.2, 7.1, 25);
  assert.ok(q.includes('"leisure"="fishing"') && q.includes('"amenity"="restaurant"'));
  assert.ok(!/\["name"~"[^"]*"\,i\]\["tourism"\]/.test(q), 'keine Namenssuche über alle Objekte');
});

test('one pond mapped twice (water and restaurant) appears once', () => {
  const twice = { elements: [
    { type: 'way', id: 10, center: { lat: 51.4, lon: 7.0 }, tags: { name: 'Forellenhof Kiefer', leisure: 'fishing' } },
    { type: 'node', id: 11, lat: 51.4008, lon: 7.0005, tags: { name: 'Forellenhof Kiefer', amenity: 'restaurant' } },
    { type: 'node', id: 12, lat: 51.6, lon: 7.3, tags: { name: 'Forellenhof Kiefer', amenity: 'restaurant' } },
  ] };
  assert.equal(parseOverpass(twice).length, 2);
});

test('monthly budget can differ for single months', async () => {
  const e = { MONTHLY_GOOGLE_BUDGET: '950', MONTHLY_GOOGLE_BUDGET_BY_MONTH: '2027-01=3000, 2027-02=3000' };
  assert.equal(monthlyBudget(e, '2026-12'), 950);
  assert.equal(monthlyBudget(e, '2027-01'), 3000);
  assert.equal(monthlyBudget(e, '2027-02'), 3000);
  assert.equal(monthlyBudget(e, '2027-03'), 950);
  assert.equal(monthlyBudget({}, '2027-01'), 950, 'ohne Angabe gilt der Standard');
  // Tippfehler öffnen das Budget nicht.
  assert.equal(monthlyBudget({ MONTHLY_GOOGLE_BUDGET_BY_MONTH: '2027-01=viel,27-01=9999,2027-01:5000' }, '2027-01'), 950);

  // Im Januar zählt der Worker bis 3.000, im März ist bei 950 Schluss.
  const kv = new MemKV();
  const env = { PONDS_KV: kv, ...e, DEVICE_DAILY_LIMIT: '100000' };
  kv.m.set('budget:ent:2027-01', '2999');
  kv.m.set('budget:ent:2027-03', '950');
  assert.equal((await takeBudget(env, 'a', new Date('2027-01-20T10:00:00Z'))).ok, true);
  assert.equal((await takeBudget(env, 'a', new Date('2027-01-20T10:00:01Z'))).reason, 'budget');
  assert.equal((await takeBudget(env, 'a', new Date('2027-03-02T10:00:00Z'))).reason, 'budget');
  // Das Entdecken-Budget bleibt davon unberührt.
  kv.m.set('budget:disc:2027-01', '4500');
  assert.equal((await takeBudget(env, 'a', new Date('2027-01-20T10:00:02Z'), 'disc')).reason, 'budget');
});
