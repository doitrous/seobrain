// Minimal stand-in for seo-hub used by tests/hub.test.sh. Records requests, answers the contract.
const http = require('node:http')
const log = []
let flaky = 0 // number of 500s to return before succeeding on /api/plan
let down = 0 // number of requests to force to 500 (exhaustion test)
let contractVersion = '1.21.0' // GET /api/contracts/version; /__contract-major-bump flips this to test the abort path
let healthEmpty = false // /__health-empty: GET /api/health-queue answers with nothing to fix
let mockJobs = [] // GET /api/jobs; /__set-jobs (POST body {jobs:[...]}) seeds it for a test
let mockBriefs = [] // GET /api/briefs; /__set-briefs (POST body {briefs:[...]}) seeds it for a test
const STEP_NAME = /^(research|outline|draft|audit|checklist|image_brief|localize:[a-z-]+)$/
const server = http.createServer((req, res) => {
  let body = ''
  req.on('data', (c) => (body += c))
  req.on('end', () => {
    const multipart = /^multipart/.test(req.headers['content-type'] || '')
    const parsed = body ? (multipart ? { multipart: body } : JSON.parse(body)) : null
    log.push({ method: req.method, url: req.url, auth: req.headers.authorization, body: parsed })
    const send = (code, obj) => { res.writeHead(code, { 'content-type': 'application/json' }); res.end(JSON.stringify(obj)) }
    if (req.headers.authorization !== 'Bearer tok') return send(401, { error: 'unauthorized' })
    if (req.url === '/__log') return send(200, log)
    if (req.url === '/__down') { down = 5; return send(200, {}) }
    if (req.url === '/__flaky') { flaky = 2; return send(200, {}) }
    if (req.url === '/__contract-major-bump') { contractVersion = '2.0.0'; return send(200, {}) }
    if (req.url === '/__contract-reset') { contractVersion = '1.21.0'; return send(200, {}) }
    if (req.url === '/__health-empty') { healthEmpty = true; return send(200, {}) }
    if (req.url === '/__set-briefs') { mockBriefs = parsed.briefs; return send(200, {}) }
    if (req.url === '/__set-jobs') { mockJobs = parsed.jobs; return send(200, {}) }
    if (down > 0) { down--; return send(500, { error: 'down' }) }
    if (req.url === '/api/contracts/version') return send(200, { version: contractVersion })
    if (req.url === '/api/plan') { if (flaky > 0) { flaky--; return send(500, { error: 'boom' }) } return send(200, { weekOf: '2026-08-31', publishingPaused: false, sites: [{ site: { id: 1, slug: 's', translateLocales: ['ar-SA'], publishingPaused: false, requireApproval: false, draftOnly: false }, neededThisWeek: 1 }, { site: { id: 2, slug: 'paused', translateLocales: ['ar-SA'], publishingPaused: true, requireApproval: true, draftOnly: false }, neededThisWeek: 1 }, { site: { id: 3, slug: 'forced', translateLocales: ['ar-SA'] }, neededThisWeek: 0, forcedTopics: [{ id: 7 }] }, { site: { id: 4, slug: 'idle', translateLocales: [] }, neededThisWeek: 0, forcedTopics: [] }] }) }
    if (req.url === '/api/health-queue') return send(200, { generatedAt: 't', publishingPaused: false, sites: healthEmpty ? [] : [
      { site: { id: 1, slug: 's', publishingPaused: false }, brokenLinks: [{ jobId: 42, checkedAt: 't', broken: [{ url: 'https://dead.example', status: 404 }] }], techIssues: [], notIndexed: [{ issueId: 5, engine: 'bing', url: 'https://s.example/a', state: 'not crawled', jobId: 42, locale: 'en-GB' }], optimize: [] },
      { site: { id: 2, slug: 'paused', publishingPaused: true }, brokenLinks: [], techIssues: [{ issueId: 6, kind: 'missing_title', jobId: 50 }], notIndexed: [], optimize: [{ opportunityId: 1, jobId: 50 }] }] })
    // hero images: 60 has a real photo, 61 only the hub's placeholder card (small PNG), anything else none
    if (/^\/api\/jobs\/42\/image$/.test(req.url) && req.method === 'POST') return send(200, { job: { id: 42, state: 'scheduled' } })
    if (req.url === '/api/images/job/60') { res.writeHead(200, { 'content-type': 'image/jpeg' }); return res.end(Buffer.alloc(2000)) }
    if (req.url === '/api/images/job/61') { res.writeHead(200, { 'content-type': 'image/png' }); return res.end(Buffer.alloc(2000)) }
    if (/^\/api\/images\/job\//.test(req.url)) return send(404, { error: 'not found' })
    if (/^\/api\/jobs\/42\/republish$/.test(req.url) && req.method === 'POST') return send(200, { job: { id: 42, state: 'published', error: null } })
    if (/^\/api\/jobs\/43\/republish$/.test(req.url) && req.method === 'POST') return send(409, { error: 'audit_failed', issues: [{ code: 'intro_keyword', severity: 'critical' }] })
    if (req.url === '/api/translate-queue') return send(200, { enabled: true, jobs: [{ jobId: 42, siteId: 1, siteSlug: 's', primaryLang: 'en', sourceLocale: 'en-GB', locales: [{ locale: 'fr-FR', lang: 'fr', country: 'FR', rework: false }], langs: ['fr'] }] })
    if (req.url === '/api/runs' && req.method === 'POST') return send(201, { run: { id: 7 } })
    if (/^\/api\/runs\/\d+$/.test(req.url) && req.method === 'PATCH') return send(200, { run: { id: 7, summary: log.at(-1).body.summary } })
    if (req.url === '/api/jobs' && req.method === 'POST') return send(201, { job: { id: 42, state: 'planned', weekOf: '2026-08-31' } })
    if (req.url === '/api/jobs' && req.method === 'GET') return send(200, { jobs: mockJobs })
    if (/^\/api\/briefs\?/.test(req.url) && req.method === 'GET') return send(200, { briefs: mockBriefs })
    // contract 1.21.0: site 1 has markets SA/ar and EG/en; country outside them → 400; keyword "capped" → 429
    if (/^\/api\/sites\/(1|s)\/keyword-metrics$/.test(req.url) && req.method === 'POST') {
      const b = parsed || {}
      if (!['SA', 'EG'].includes(String(b.country).toUpperCase())) return send(400, { error: 'unknown_market' })
      if (!Array.isArray(b.keywords) || !b.keywords.length) return send(400, { error: 'bad keywords' })
      if (b.keywords.includes('capped')) return send(429, { error: 'dataforseo_cap' })
      return send(200, { source: 'dataforseo', results: b.keywords.map((k, i) => ({ keyword: k, volume: i ? null : 320, cpc: i ? null : 0.4, competition: i ? null : 0.3 })) })
    }
    if (/^\/api\/sites\/(1|s)\/serp$/.test(req.url) && req.method === 'POST') {
      const b = parsed || {}
      if (!['SA', 'EG'].includes(String(b.country).toUpperCase()) || !b.keyword) return send(400, { error: 'unknown_market' })
      if (b.keyword === 'free') return send(200, { source: 'free', keyword: b.keyword, results: [], features: {} })
      return send(200, { source: 'dataforseo', keyword: b.keyword, results: [{ position: 1, url: 'https://a.example/x', title: 'A' }], features: { aiOverview: true } })
    }
    if (/^\/api\/jobs\/42\/steps$/.test(req.url)) {
      if (!parsed || !STEP_NAME.test(parsed.name)) return send(400, { error: 'bad step' })
      return send(200, { job: { id: 42, state: 'researched' } })
    }
    if (/^\/api\/jobs\/42\/audit$/.test(req.url)) return send(200, { pass: false, issues: [{ code: 'x', severity: 'error', message: 'm' }] })
    if (/^\/api\/jobs\/42\/articles$/.test(req.url)) {
      if (req.method === 'GET') return send(200, { articles: [{ lang: 'en', title: 'T', slug: 't' }] })
      const b = parsed || {}
      const ok = ['lang', 'title', 'slug'].every((k) => typeof b[k] === 'string' && b[k].length > 0)
      if (!ok) return send(400, { error: 'bad article' })
      return send(200, { article: { id: 1 } })
    }
    if (/^\/api\/jobs\/42\/schedule$/.test(req.url)) return send(200, { job: { id: 42, state: 'scheduled' } })
    if (/^\/api\/jobs\/99\/schedule$/.test(req.url)) return send(404, { error: 'not found' })
    send(404, { error: 'no route' })
  })
})
server.listen(Number(process.env.PORT || 3999), () => console.log('mock-hub listening'))
