#!/bin/sh
set -eu

if [ "$#" -ne 2 ]; then
    echo "Usage: tests/project.sh <image> <existing-nuxt-project>" >&2
    exit 2
fi

image=$1
platform=$(docker image inspect "$image" --format '{{.Os}}/{{.Architecture}}')
project=$(cd "$2" && pwd)
test -f "$project/package.json"
test -f "$project/package-lock.json"

test_dir=$(mktemp -d)
test_image="docker-nuxt-project:$(basename "$test_dir" | tr '[:upper:]' '[:lower:]')"
container_id=
cleanup() {
    if [ -n "$container_id" ]; then
        docker rm -f "$container_id" > /dev/null 2>&1 || true
    fi
    docker image rm "$test_image" > /dev/null 2>&1 || true
    rm -rf "$test_dir"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# Never mount the original project or copy credentials and generated artifacts.
mkdir "$test_dir/app"
rsync -a \
    --exclude=node_modules --exclude=.nuxt --exclude=.output --exclude=.data \
    --exclude=.git --exclude=.env --exclude='.env.*' --exclude=.npmrc \
    --exclude='.yarnrc*' --exclude=.aws --exclude=.ssh \
    --exclude='*.pem' --exclude='*.key' --exclude=.DS_Store \
    "$project/" "$test_dir/app/"

cat > "$test_dir/Dockerfile" <<'DOCKERFILE'
ARG BASE_IMAGE=docker-nuxt-smoke:local
FROM ${BASE_IMAGE} AS build
COPY app/ /app/
RUN sha256sum package.json package-lock.json > /tmp/project-checksums \
    && NUXT_TELEMETRY_DISABLED=1 /main-entrypoint.sh build \
    && test -s .output/server/index.mjs \
    && sha256sum -c /tmp/project-checksums \
    && node -p '"Tested existing Nuxt " + require("./node_modules/nuxt/package.json").version'

FROM ${BASE_IMAGE}
COPY --from=build /app/ /app/
DOCKERFILE

docker build --platform "$platform" --no-cache --build-arg "BASE_IMAGE=$image" -t "$test_image" "$test_dir"

check_http() {
    docker exec -i "$container_id" node --input-type=module <<'JS'
import assert from 'node:assert/strict';
import { setTimeout } from 'node:timers/promises';
let lastError;
for (let attempt = 0; attempt < 120; attempt++) {
    try {
        const response = await fetch('http://127.0.0.1:3000/', { signal: AbortSignal.timeout(2000) });
        assert.equal(response.status, 200);
        assert.match(await response.text(), /<html[\s>]/i);
        process.exit(0);
    } catch (error) {
        lastError = error;
        await setTimeout(500);
    }
}
throw lastError;
JS
}

container_id=$(docker run --platform "$platform" --rm -d -e NODE_ENV=production -e NUXT_TELEMETRY_DISABLED=1 "$test_image")
if ! check_http; then
    docker logs "$container_id"
    exit 1
fi
docker rm -f "$container_id" > /dev/null
container_id=
echo "Existing-project production HTTP test passed."

if docker run --platform "$platform" --rm --entrypoint node "$test_image" -e 'process.exit(require("./package.json").scripts?.dev ? 0 : 1)'; then
    container_id=$(docker run --platform "$platform" --rm -d -e NUXT_TELEMETRY_DISABLED=1 "$test_image" npm run dev -- --host 0.0.0.0 --port 3000)
    if ! check_http; then
        docker logs "$container_id"
        exit 1
    fi
    echo "Existing-project development HTTP test passed."
fi

echo "Existing project passed with $image: $project"
