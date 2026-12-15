#!/bin/sh
set -eu

image=${1:-docker-nuxt-smoke:local}

if [ "$#" -eq 0 ]; then
    docker build --pull -t "$image" .
fi
docker run --rm --entrypoint sh "$image" -eu -c '
    test "$(node --version)" = "v26.15.0"
    test "$(npm --version)" = "11.21.3"
    test "$(cat /etc/alpine-release | cut -d. -f1,2)" = "3.24"
'

./tests/npm.sh "$image"
