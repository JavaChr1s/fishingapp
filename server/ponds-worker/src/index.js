/**
 * Kescher Teich-API (Cloudflare Worker)
 *
 * GET /v1/ponds?lat=51.2&lng=7.1&radius_km=25&ratings=0|1
 *   Header: X-Kescher-Token: <APP_TOKEN>, X-Kescher-Device: <anonyme Installations-ID>
 *
 * Datenquellen und was wir speichern (Google Maps Platform Terms beachtet):
 *  - OpenStreetMap: Namen, Adressen, Koordinaten. Dürfen wir speichern (ODbL),
 *    Cache 7 Tage je Kachel.
 *  - Google place_id: darf dauerhaft gespeichert werden. Wir speichern die
 *    Zuordnung OSM-Teich -> place_id ohne Ablauf.
 *  - Google-Koordinaten: höchstens 30 Tage. Wir speichern place_id + lat/lng je
 *    Kachel mit 29 Tagen Ablauf, damit auch normale Nutzer alle Teiche sehen.
 *  - Google-Namen, Sterne, Bewertungszahl, Adresse: NIE gespeichert, nur live
 *    an Pro-Nutzer durchgereicht (ratings=1).
 *
 * Abrufarten und Kostenbremse:
 *  - Entdecken (Text Search Pro, 5.000 frei/Monat): nur wenn für eine Kachel
 *    noch keine Google-IDs im Cache sind. Budget DISCOVERY_BUDGET.
 *  - Sterne (Text Search Enterprise, 1.000 frei/Monat): nur für Pro (ratings=1).
 *    Budget MONTHLY_GOOGLE_BUDGET (einzelne Monate abweichend über
 *    MONTHLY_GOOGLE_BUDGET_BY_MONTH), dazu DEVICE_DAILY_LIMIT je Gerät und Tag.
 *  Ist ein Budget erschöpft, kommen weiter alle gecachten Teiche zurück.
 *
 * Bindings/Secrets (siehe wrangler.toml und README.md):
 *  KV-Namespace PONDS_KV, Secrets GOOGLE_PLACES_KEY und APP_TOKEN.
 */

export const DEFAULTS = {
  MONTHLY_GOOGLE_BUDGET: 950,
  DISCOVERY_BUDGET: 4500,
  DEVICE_DAILY_LIMIT: 15,
  OSM_CACHE_SECONDS: 7 * 24 * 3600,
  OSM_EMPTY_CACHE_SECONDS: 6 * 3600,
  OSM_TIMEOUT_MS: 8000,
  GOOGLE_COORD_SECONDS: 29 * 24 * 3600,
  MAX_RADIUS_KM: 50,
};

const GOOGLE_URL = 'https://places.googleapis.com/v1/places:searchText';
const FIELDS_ENTERPRISE = [
  'places.id',
  'places.displayName',
  'places.location',
  'places.rating',
  'places.userRatingCount',
  'places.formattedAddress',
  'places.googleMapsUri',
].join(',');
// Nur Felder der Pro-SKU: günstiger, 5.000 Abrufe pro Monat frei.
const FIELDS_DISCOVERY = ['places.id', 'places.displayName', 'places.location'].join(',');
const GOOGLE_QUERY = 'Forellenhof Forellensee Angelteich Angelpark';
// Öffentliche Overpass-Server, in dieser Reihenfolge. Stand 12/2026 aus einem
// Worker heraus getestet: openstreetmap.fr antwortet in 1–2 s, overpass-api.de
// lehnt Verbindungen von Cloudflare ab (521), private.coffee fiel zeitweise aus.
const OVERPASS_URLS = [
  'https://overpass.openstreetmap.fr/api/interpreter',
  'https://overpass.private.coffee/api/interpreter',
  'https://overpass-api.de/api/interpreter',
];
// Bewusst eng: „Angel“ allein träfe auch „Pizzeria Angelo“ und „evangelisch“.
const NAME_PATTERN =
  'Forellen|Angel(park|teich|see|paradies|hof|anlage|weiher|oase)|Fischzucht|Fischteich|Fischerhof|Fliegenfisch';
const NAME_RE = new RegExp(NAME_PATTERN, 'i');
// Vereinsgewässer sind keine Angelteiche für Tagesgäste.
const CLUB_RE = /verein|e\.\s?v\.|\b(asv|sfv|sfc|fsv|sav|afv|bsv|ksfv)\b|gemeinschaft|\bclub\b/i;
// Schlagworte mit Index (schnell), dazu Namenssuche nur in wenigen Kategorien.
const NAME_TAGS = [
  ['amenity', 'restaurant'],
  ['amenity', 'cafe'],
  ['amenity', 'fast_food'],
  ['tourism', 'attraction'],
  ['shop', 'seafood'],
  ['leisure', 'sports_centre'],
];

export default {
  async fetch(request, env, ctx) {
    try {
      return await handle(request, env, ctx);
    } catch (e) {
      return json({ error: 'internal', message: String(e && e.message ? e.message : e) }, 500);
    }
  },
};

export async function handle(request, env, ctx, now = new Date()) {
  const url = new URL(request.url);
  if (url.pathname === '/v1/health') return json({ ok: true });
  if (url.pathname !== '/v1/ponds' || request.method !== 'GET') return json({ error: 'not_found' }, 404);
  if (!env.APP_TOKEN || request.headers.get('X-Kescher-Token') !== env.APP_TOKEN) {
    return json({ error: 'unauthorized' }, 401);
  }
  const lat = Number(url.searchParams.get('lat'));
  const lng = Number(url.searchParams.get('lng'));
  if (!Number.isFinite(lat) || !Number.isFinite(lng) || Math.abs(lat) > 90 || Math.abs(lng) > 180) {
    return json({ error: 'bad_request', message: 'lat/lng fehlen' }, 400);
  }
  const maxRadius = num(env.MAX_RADIUS_KM, DEFAULTS.MAX_RADIUS_KM);
  const radiusKm = clamp(Number(url.searchParams.get('radius_km') || 25), 1, maxRadius);
  const wantRatings = url.searchParams.get('ratings') === '1';
  const device = (request.headers.get('X-Kescher-Device') || 'anon').slice(0, 64);
  const doFetch = fetchImpl(env);
  const kv = env.PONDS_KV;

  const osmResult = await osmPonds(env, ctx, lat, lng, radiusKm, doFetch);
  const osm = osmResult.list;
  let googleError = null; // z. B. { status: 403, reason: 'SERVICE_DISABLED' }, nie der Key selbst

  let live = null; // Google-Treffer mit Sternen (nur Pro, nie gespeichert)
  let ratings = 'skipped';
  let budgetLeft = null;
  if (wantRatings && env.GOOGLE_PLACES_KEY) {
    const gate = await takeBudget(env, device, now, 'ent');
    budgetLeft = gate.left;
    if (gate.ok) {
      try {
        live = await googleSearch(env, lat, lng, radiusKm, doFetch, FIELDS_ENTERPRISE);
        ratings = 'live';
      } catch (e) {
        ratings = 'error';
        googleError = describeError(e);
      }
    } else {
      ratings = gate.reason; // 'budget' oder 'device_limit'
    }
  }

  // Google-IDs + Koordinaten der Kachel (≤ 29 Tage) für alle Nutzer.
  const cellKey = googleCellKey(lat, lng, radiusKm);
  let ids = kv ? await kv.get(cellKey, 'json') : null;
  let fresh = live;
  if (!ids && !live && env.GOOGLE_PLACES_KEY) {
    const gate = await takeBudget(env, device, now, 'disc');
    if (gate.ok) {
      try {
        fresh = await googleSearch(env, lat, lng, radiusKm, doFetch, FIELDS_DISCOVERY);
      } catch (e) {
        fresh = null;
        googleError = googleError || describeError(e);
      }
    }
  }
  if (fresh) {
    ids = fresh.map((g) => ({ placeId: g.placeId, lat: g.lat, lng: g.lng }));
    if (kv) {
      const ttl = num(env.GOOGLE_COORD_SECONDS, DEFAULTS.GOOGLE_COORD_SECONDS);
      await kv.put(cellKey, JSON.stringify(ids), { expirationTtl: Math.min(ttl, DEFAULTS.GOOGLE_COORD_SECONDS) });
    }
  }

  // Zuordnung OSM -> place_id: neu lernen (mit Google-Namen, nur im Speicher) oder aus dem Cache lesen.
  const mapping = await loadMapping(kv, osm);
  if (fresh) await learnMapping(kv, osm, fresh, mapping);

  const places = (live ? mergeLive(osm, live, mapping) : mergeCached(osm, ids || [], mapping))
    .map((p) => ({ ...p, distanceKm: round(haversineKm(lat, lng, p.lat, p.lng), 1) }))
    .filter((p) => p.distanceKm <= radiusKm)
    .sort((a, b) => a.distanceKm - b.distanceKm);

  return json({
    ratings,
    budgetLeft,
    osm: osmResult.ok ? 'ok' : 'error',
    ...(osmResult.ok ? {} : { osmErrors: osmResult.errors }),
    ...(googleError ? { googleError } : {}),
    attribution: {
      osm: '© OpenStreetMap-Mitwirkende (ODbL)',
      google: places.some((p) => p.placeId) ? 'Standorte und Bewertungen: Google' : null,
    },
    places,
  });
}

export function googleCellKey(lat, lng, radiusKm) {
  return osmCellKey(lat, lng, radiusKm).replace('osm:v1', 'g:v1');
}

async function loadMapping(kv, osm) {
  const map = new Map();
  if (!kv) return map;
  await Promise.all(
    osm.map(async (o) => {
      const id = await kv.get(`map:v1:${o.osmId}`);
      if (id) map.set(o.osmId, id);
    }),
  );
  return map;
}

async function learnMapping(kv, osm, google, mapping) {
  const pairs = matchPairs(osm, google);
  for (const [oi, gi] of pairs) {
    const o = osm[oi];
    const id = google[gi].placeId;
    if (mapping.get(o.osmId) !== id) {
      mapping.set(o.osmId, id);
      if (kv) await kv.put(`map:v1:${o.osmId}`, id); // place_id darf dauerhaft gespeichert werden
    }
  }
}

// ---------------------------------------------------------------- OSM

export function osmCellKey(lat, lng, radiusKm) {
  // Kacheln von 0,1° (~11 km) und gerundeter Radius, damit Nachbarn den Cache teilen.
  const r = radiusKm <= 10 ? 10 : radiusKm <= 25 ? 25 : 50;
  return `osm:v1:${(Math.round(lat * 10) / 10).toFixed(1)}:${(Math.round(lng * 10) / 10).toFixed(1)}:${r}`;
}

export function overpassQuery(lat, lng, radiusKm) {
  const r = Math.round((radiusKm <= 10 ? 10 : radiusKm <= 25 ? 25 : 50) * 1000 + 8000);
  const around = `(around:${r},${lat.toFixed(3)},${lng.toFixed(3)})`;
  const byName = NAME_TAGS.map(([k, v]) => `nwr["${k}"="${v}"]["name"~"${NAME_PATTERN}",i]${around};`).join('\n');
  return `[out:json][timeout:8];(
nwr["leisure"="fishing"]["name"]${around};
nwr["landuse"="aquaculture"]["name"]${around};
nwr["sport"="fishing"]["name"]${around};
${byName}
);out center tags 300;`;
}

/** Angelteich für Tagesgäste? Namen wie „Forellenhof“ zählen immer, Vereine nie. */
export function isPond(tags) {
  const name = tags.name || '';
  if (NAME_RE.test(name)) return true;
  if (CLUB_RE.test(name)) return false;
  return tags.leisure === 'fishing' || tags.sport === 'fishing';
}

export function parseOverpass(data) {
  const out = [];
  for (const el of (data && data.elements) || []) {
    const t = el.tags || {};
    const lat = el.lat ?? (el.center && el.center.lat);
    const lng = el.lon ?? (el.center && el.center.lon);
    if (!t.name || !Number.isFinite(lat) || !Number.isFinite(lng) || !isPond(t)) continue;
    // Derselbe Hof ist oft mehrfach erfasst (Teich, Gaststätte, Gelände).
    const key = t.name.toLowerCase();
    if (out.some((o) => o.name.toLowerCase() === key && haversineKm(o.lat, o.lng, lat, lng) < 0.5)) continue;
    const street = [t['addr:street'], t['addr:housenumber']].filter(Boolean).join(' ');
    const city = [t['addr:postcode'], t['addr:city']].filter(Boolean).join(' ');
    out.push({
      osmId: `${el.type}/${el.id}`,
      name: t.name,
      lat,
      lng,
      address: [street, city].filter(Boolean).join(', ') || null,
      website: t.website || t['contact:website'] || null,
      phone: t.phone || t['contact:phone'] || null,
      openingHours: t.opening_hours || null,
    });
  }
  return out;
}

async function osmPonds(env, ctx, lat, lng, radiusKm, doFetch) {
  const key = osmCellKey(lat, lng, radiusKm);
  const cached = env.PONDS_KV ? await env.PONDS_KV.get(key, 'json') : null;
  if (cached) return { list: cached, ok: true };
  const body = 'data=' + encodeURIComponent(overpassQuery(lat, lng, radiusKm));
  let list = null;
  const errors = [];
  for (const url of OVERPASS_URLS) {
    const host = new URL(url).host;
    try {
      const res = await doFetch(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded', 'User-Agent': 'KescherPondsWorker/1.0' },
        body,
        signal: AbortSignal.timeout(num(env.OSM_TIMEOUT_MS, DEFAULTS.OSM_TIMEOUT_MS)),
      });
      if (!res.ok) {
        errors.push(`${host}: ${res.status}`);
        continue;
      }
      // Overpass meldet Ausfälle und Zeitüberschreitungen teils mit Status 200:
      // als HTML-Seite oder als JSON mit „remark“ und leerer Liste.
      const data = await res.json();
      if (!data || !Array.isArray(data.elements) || (data.remark && data.elements.length === 0)) {
        errors.push(`${host}: ${String((data && data.remark) || 'keine Daten').slice(0, 80)}`);
        continue;
      }
      list = parseOverpass(data);
      break;
    } catch (e) {
      errors.push(`${host}: ${String(e && e.message ? e.message : e).slice(0, 80)}`);
    }
  }
  // Fehler nicht cachen, damit der nächste Aufruf es neu versucht.
  if (!list) return { list: [], ok: false, errors };
  if (env.PONDS_KV) {
    // Eine leere Liste nur kurz merken: Sie kann auch an lückenhaften Daten liegen.
    const ttl = list.length
      ? num(env.OSM_CACHE_SECONDS, DEFAULTS.OSM_CACHE_SECONDS)
      : DEFAULTS.OSM_EMPTY_CACHE_SECONDS;
    const put = env.PONDS_KV.put(key, JSON.stringify(list), { expirationTtl: ttl });
    if (ctx && ctx.waitUntil) ctx.waitUntil(put);
    else await put;
  }
  return { list, ok: true };
}

// ---------------------------------------------------------------- Google

async function googleSearch(env, lat, lng, radiusKm, doFetch, fields) {
  const res = await doFetch(GOOGLE_URL, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'X-Goog-Api-Key': env.GOOGLE_PLACES_KEY,
      'X-Goog-FieldMask': fields,
    },
    body: JSON.stringify({
      textQuery: GOOGLE_QUERY,
      languageCode: 'de',
      regionCode: 'DE',
      pageSize: 20,
      locationBias: { circle: { center: { latitude: lat, longitude: lng }, radius: Math.min(radiusKm, 50) * 1000 } },
    }),
  });
  if (!res.ok) {
    // Google nennt den Grund im Fehlerkörper, z. B. SERVICE_DISABLED (API nicht
    // aktiviert), API_KEY_SERVICE_BLOCKED (Key-Einschränkung) oder BILLING_DISABLED.
    let reason = null;
    let detailText = null;
    try {
      const text = await res.text();
      detailText = text.slice(0, 240);
      const err = JSON.parse(text).error || {};
      const detail = (err.details || []).find((d) => d && d.reason);
      reason = (detail && detail.reason) || err.status || null;
      if (err.message) detailText = String(err.message).slice(0, 240);
    } catch (e) {
      // kein JSON
    }
    const error = new Error(`google ${res.status}`);
    error.status = res.status;
    error.reason = reason;
    error.detail = detailText;
    throw error;
  }
  const data = await res.json();
  return (data.places || [])
    .filter((p) => p.location)
    .map((p) => ({
      placeId: p.id,
      name: (p.displayName && p.displayName.text) || '',
      lat: p.location.latitude,
      lng: p.location.longitude,
      rating: typeof p.rating === 'number' ? p.rating : null,
      ratingCount: typeof p.userRatingCount === 'number' ? p.userRatingCount : 0,
      address: p.formattedAddress || null,
      mapsUri: p.googleMapsUri || null,
    }));
}

function describeError(e) {
  return {
    status: e && Number.isFinite(e.status) ? e.status : null,
    reason: e && e.reason ? String(e.reason).slice(0, 60) : e && e.message ? String(e.message).slice(0, 60) : null,
    ...(e && e.detail ? { message: e.detail } : {}),
  };
}

/**
 * Sterne-Budget für den Monat [month] ('YYYY-MM'). MONTHLY_GOOGLE_BUDGET_BY_MONTH
 * setzt für einzelne Monate einen eigenen Wert, z. B. '2027-01=3000,2027-02=3000'.
 * Alle anderen Monate nutzen MONTHLY_GOOGLE_BUDGET. Unlesbare Einträge werden
 * übergangen, damit ein Tippfehler das Budget nicht öffnet.
 */
export function monthlyBudget(env, month) {
  const base = num(env.MONTHLY_GOOGLE_BUDGET, DEFAULTS.MONTHLY_GOOGLE_BUDGET);
  for (const part of String(env.MONTHLY_GOOGLE_BUDGET_BY_MONTH || '').split(',')) {
    const m = /^\s*(\d{4}-\d{2})\s*=\s*(\d+)\s*$/.exec(part);
    if (m && m[1] === month) return Number(m[2]);
  }
  return base;
}

/**
 * Zählt einen Google-Abruf gegen das Monatsbudget der Art [kind]
 * ('ent' = Sterne, 'disc' = Entdecken) und das Gerätebudget.
 */
export async function takeBudget(env, device, now = new Date(), kind = 'ent') {
  const kv = env.PONDS_KV;
  const month = now.toISOString().slice(0, 7);
  const monthly =
    kind === 'disc'
      ? num(env.DISCOVERY_BUDGET, DEFAULTS.DISCOVERY_BUDGET)
      : monthlyBudget(env, month);
  const daily = num(env.DEVICE_DAILY_LIMIT, DEFAULTS.DEVICE_DAILY_LIMIT);
  if (!kv) return { ok: false, reason: 'budget', left: 0 };
  const day = now.toISOString().slice(0, 10);
  const mKey = `budget:${kind}:${month}`;
  const dKey = `device:${day}:${await sha256(device)}`;
  const used = Number((await kv.get(mKey)) || 0);
  if (used >= monthly) return { ok: false, reason: 'budget', left: 0 };
  const dUsed = Number((await kv.get(dKey)) || 0);
  if (dUsed >= daily) return { ok: false, reason: 'device_limit', left: monthly - used };
  // KV ist nicht atomar. Gleichzeitige Abrufe können den Zähler knapp
  // überholen, deshalb liegen die Standardbudgets unter den Freikontingenten.
  await kv.put(mKey, String(used + 1), { expirationTtl: 40 * 24 * 3600 });
  await kv.put(dKey, String(dUsed + 1), { expirationTtl: 2 * 24 * 3600 });
  return { ok: true, left: monthly - used - 1 };
}

// ---------------------------------------------------------------- Merge

/**
 * Paare (osmIndex, googleIndex): ≤ 300 m und ähnlicher Name, oder ≤ 80 m.
 */
export function matchPairs(osm, google) {
  const used = new Set();
  const pairs = [];
  osm.forEach((o, oi) => {
    let best = null;
    let bestD = Infinity;
    google.forEach((g, i) => {
      if (used.has(i)) return;
      const d = haversineKm(o.lat, o.lng, g.lat, g.lng) * 1000;
      if ((d <= 300 && nameSimilar(o.name, g.name)) || d <= 80) {
        if (d < bestD) {
          bestD = d;
          best = i;
        }
      }
    });
    if (best !== null) {
      used.add(best);
      pairs.push([oi, best]);
    }
  });
  return pairs;
}

const osmOnly = (o) => ({ ...o, source: 'osm', placeId: null, rating: null, ratingCount: 0, mapsUri: null });

/** Pro: OSM-Teiche mit live geladenen Google-Daten (Sterne) zusammenführen. */
export function mergeLive(osm, google, mapping = new Map()) {
  const byId = new Map(google.map((g, i) => [g.placeId, i]));
  const used = new Set();
  const out = osm.map((o) => {
    let gi = mapping.has(o.osmId) ? byId.get(mapping.get(o.osmId)) : undefined;
    if (gi === undefined || used.has(gi)) {
      const free = google.map((g, i) => i).filter((i) => !used.has(i));
      const pair = matchPairs([o], free.map((i) => google[i]))[0];
      gi = pair ? free[pair[1]] : undefined;
    }
    if (gi === undefined) return osmOnly(o);
    used.add(gi);
    const g = google[gi];
    return {
      ...o,
      source: 'osm+google',
      address: o.address || g.address,
      placeId: g.placeId,
      rating: g.rating,
      ratingCount: g.ratingCount,
      mapsUri: g.mapsUri,
      googleName: g.name,
    };
  });
  google.forEach((g, i) => {
    if (!used.has(i)) out.push({ osmId: null, source: 'google', website: null, phone: null, openingHours: null, ...g });
  });
  return out;
}

/**
 * Alle Nutzer: OSM-Teiche plus gecachte Google-IDs/Koordinaten, ohne
 * Google-Inhalte. Teiche, die nur Google kennt, haben keinen Namen.
 */
export function mergeCached(osm, ids, mapping = new Map()) {
  const byId = new Map(ids.map((g, i) => [g.placeId, i]));
  const used = new Set();
  const out = osm.map((o) => {
    let gi = mapping.has(o.osmId) ? byId.get(mapping.get(o.osmId)) : undefined;
    if (gi === undefined) {
      // Ohne gelernte Zuordnung nur bei fast identischer Position verknüpfen.
      let bestD = 80;
      ids.forEach((g, i) => {
        if (used.has(i)) return;
        const d = haversineKm(o.lat, o.lng, g.lat, g.lng) * 1000;
        if (d <= bestD) {
          bestD = d;
          gi = i;
        }
      });
    }
    const placeId = gi !== undefined ? ids[gi].placeId : mapping.get(o.osmId) || null;
    if (gi !== undefined) used.add(gi);
    return { ...osmOnly(o), source: placeId ? 'osm+google' : 'osm', placeId };
  });
  ids.forEach((g, i) => {
    if (!used.has(i)) {
      out.push({ osmId: null, source: 'google', name: null, address: null, website: null, phone: null, openingHours: null,
        rating: null, ratingCount: 0, mapsUri: null, placeId: g.placeId, lat: g.lat, lng: g.lng });
    }
  });
  return out;
}

export function nameSimilar(a, b) {
  const tok = (s) =>
    new Set(
      String(s || '')
        .toLowerCase()
        .normalize('NFKD')
        .replace(/[^a-z0-9äöüß ]/g, ' ')
        .split(/\s+/)
        .filter((w) => w.length > 3),
    );
  const ta = tok(a);
  const tb = tok(b);
  for (const w of ta) if (tb.has(w)) return true;
  return false;
}

// ---------------------------------------------------------------- Helpers

export function haversineKm(lat1, lng1, lat2, lng2) {
  const R = 6371;
  const dLat = ((lat2 - lat1) * Math.PI) / 180;
  const dLng = ((lng2 - lng1) * Math.PI) / 180;
  const a = Math.sin(dLat / 2) ** 2 + Math.cos((lat1 * Math.PI) / 180) * Math.cos((lat2 * Math.PI) / 180) * Math.sin(dLng / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(a));
}

async function sha256(s) {
  const buf = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(s));
  return [...new Uint8Array(buf)].slice(0, 12).map((b) => b.toString(16).padStart(2, '0')).join('');
}

function fetchImpl(env) {
  return env.__fetch || fetch;
}
const num = (v, d) => (v === undefined || v === null || v === '' || Number.isNaN(Number(v)) ? d : Number(v));
const clamp = (v, lo, hi) => (Number.isFinite(v) ? Math.min(hi, Math.max(lo, v)) : hi);
const round = (v, d) => Math.round(v * 10 ** d) / 10 ** d;

function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' },
  });
}
