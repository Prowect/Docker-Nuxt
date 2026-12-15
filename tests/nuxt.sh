#!/bin/sh
set -eu

image=${1:-docker-nuxt-smoke:local}

# The fixture and its dependencies live only in this disposable container.
docker run --rm -i -e NUXT_TELEMETRY_DISABLED=1 --entrypoint sh "$image" -eu -s <<'SH'
printf '{"private":true,"scripts":{"build":"nuxt build"},"dependencies":{"nuxt":"^4.0.0"}}\n' > package.json
printf 'export default defineNuxtConfig({ nitro: { preset: "node-server" } })\n' > nuxt.config.ts
mkdir -p app server/api
printf '<template><main>prowect-nuxt-production-ok</main></template>\n' > app/app.vue
printf 'export default defineEventHandler(() => ({ status: "ok" }))\n' > server/api/health.get.ts
npm install --package-lock-only --ignore-scripts --no-audit --no-fund

# Installs from the lockfile and exercises the image's production build path.
/main-entrypoint.sh build
test -s .output/server/index.mjs
node -p '"Tested Nuxt " + require("./node_modules/nuxt/package.json").version'

# The server must work from the built output without project node_modules.
rm -rf node_modules
NODE_ENV=production /main-entrypoint.sh > /tmp/nuxt-server.log 2>&1 &
server_pid=$!
trap 'kill "$server_pid" 2>/dev/null || true' EXIT
if ! node --input-type=module <<'JS'
import assert from 'node:assert/strict';
import { setTimeout } from 'node:timers/promises';
let lastError;
for (let attempt = 0; attempt < 60; attempt++) {
    try {
        const page = await fetch('http://127.0.0.1:3000/', { signal: AbortSignal.timeout(2000) });
        assert.equal(page.status, 200);
        assert.match(await page.text(), /prowect-nuxt-production-ok/);
        const health = await fetch('http://127.0.0.1:3000/api/health', { signal: AbortSignal.timeout(2000) });
        assert.equal(health.status, 200);
        assert.deepEqual(await health.json(), { status: 'ok' });
        process.exit(0);
    } catch (error) {
        lastError = error;
        await setTimeout(500);
    }
}
throw lastError;
JS
then
    cat /tmp/nuxt-server.log
    exit 1
fi
SH

echo "Nuxt 4 production build and HTTP tests passed."
