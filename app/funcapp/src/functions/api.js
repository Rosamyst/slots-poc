const { app } = require('@azure/functions');
const fs = require('fs');
const path = require('path');

function loadBuild() {
  try {
    const raw = fs.readFileSync(path.join(__dirname, '..', '..', 'version.json'), 'utf8').replace(/^\uFEFF/, '');
    return JSON.parse(raw);
  } catch (e) {
    return { version: 'dev', commit: 'local', builtAt: null };
  }
}
const build = loadBuild();

app.http('info', {
  methods: ['GET'],
  authLevel: 'anonymous',
  route: 'info',
  handler: async () => ({
    jsonBody: {
      app: 'funcapp',
      slot: process.env.WEBSITE_SLOT_NAME || 'local',
      environment: process.env.APP_ENV || 'unset',
      version: build.version,
      commit: build.commit,
      builtAt: build.builtAt
    }
  })
});

app.http('health', {
  methods: ['GET'],
  authLevel: 'anonymous',
  route: 'health',
  handler: async () => ({ status: 200, body: 'OK' })
});

// Disabled in the staging slot via AzureWebJobs.heartbeat.Disabled (sticky setting).
app.timer('heartbeat', {
  schedule: '0 */1 * * * *',
  handler: async (_timer, context) => {
    context.log(`heartbeat slot=${process.env.WEBSITE_SLOT_NAME} version=${build.version}`);
  }
});
