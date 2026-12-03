const http = require('http');
const fs = require('fs');
const path = require('path');

let build = { version: 'dev', commit: 'local', builtAt: null };
try {
  const raw = fs.readFileSync(path.join(__dirname, 'version.json'), 'utf8').replace(/^\uFEFF/, '');
  build = JSON.parse(raw);
} catch (e) { /* running locally without a stamped build */ }

const port = process.env.PORT || 8080;

http.createServer((req, res) => {
  if (req.url === '/health') {
    res.writeHead(200, { 'Content-Type': 'text/plain' });
    return res.end('OK');
  }
  const body = {
    app: 'webapp',
    slot: process.env.WEBSITE_SLOT_NAME || 'local',   // set by App Service: "Production" or "staging"
    environment: process.env.APP_ENV || 'unset',      // sticky setting
    banner: process.env.FEATURE_BANNER || 'unset',    // sticky setting
    version: build.version,                           // moves WITH the code on swap
    commit: build.commit,
    builtAt: build.builtAt
  };
  res.writeHead(200, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify(body, null, 2));
}).listen(port, () => console.log(`listening on ${port}`));
