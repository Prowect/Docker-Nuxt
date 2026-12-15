#!/bin/sh
set -eu

image=${1:-docker-nuxt-smoke:local}

# Exercise npm's tar API using a local package, without registry access.
docker run --rm -i --entrypoint sh "$image" -eu -s <<'SH'
npm_root=$(npm root -g)
test "$(node -p "require('$npm_root/npm/node_modules/tar/package.json').version")" = "7.5.24"
test "$(find /usr/local/lib/node_modules -type f -path '*/tar/package.json' | wc -l)" -eq 1
test ! -d /root/.npm/_cacache

test_dir=$(mktemp -d)
trap 'rm -rf "$test_dir"' EXIT
mkdir -p "$test_dir/package" "$test_dir/app"
printf '{"name":"prowect-nuxt-npm-smoke","version":"1.0.0","bin":{"prowect-nuxt-npm-smoke":"cli.js"}}\n' > "$test_dir/package/package.json"
printf '#!/usr/bin/env node\nconsole.log("npm-archive-ok");\n' > "$test_dir/package/cli.js"
chmod +x "$test_dir/package/cli.js"
cd "$test_dir/package"
npm pack --ignore-scripts --pack-destination "$test_dir" > /dev/null
cd "$test_dir/app"
printf '{"private":true,"dependencies":{"prowect-nuxt-npm-smoke":"file:../prowect-nuxt-npm-smoke-1.0.0.tgz"}}\n' > package.json
npm install --package-lock-only --ignore-scripts --no-audit --no-fund
npm ci --offline --ignore-scripts --no-audit --no-fund
test "$(npx --offline --no-install prowect-nuxt-npm-smoke)" = npm-archive-ok
SH

echo "npm archive, lockfile, ci and npx tests passed."
