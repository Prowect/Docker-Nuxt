# 🐳 Docker Nuxt

This Docker image provides everything you need to set up a Nuxt application. With this image you can start developing directly without any dependencies.

Following packages are included:

 - Node (26.15.0 LTS)
 - Alpine (3.24)
 - npm (11.21.3, with the compatible tar 7.5.24 security patch)

This image uses Node 26 LTS with a pinned image digest and npm 11. It contains no NGINX. Existing application dependencies are not upgraded.

npm stays on 11.x: npm 12.2.1 and 12.2.3 fail to resolve a fresh Nuxt 4.7.1 installation with `EALLOWREMOTE` under their default settings.
Known HIGH-severity findings remain in npm's tar 7 dependency; replacing it with tar 8 requires an API migration and is not included in this update.

## Tests

```sh
./tests/image-smoke.sh
./tests/nuxt.sh
```

The smoke test builds the image and verifies package versions and npm archive, lockfile, `ci` and `npx` behavior. The Nuxt test builds a fresh Nuxt 4 application and checks its production HTTP responses without project `node_modules`. Both scripts accept an existing image tag as their first argument. Test applications live only in disposable containers.

Test an existing npm-based Nuxt project against an already available image:

```sh
./tests/project.sh prowect/nuxt:latest /absolute/path/to/nuxt-project
./tests/project.sh docker-nuxt-smoke:local /absolute/path/to/nuxt-project
```

This compares production builds and production/development HTTP responses using the existing `package-lock.json`. The test copies the project into a temporary build context, excludes generated files, environment files, private package-manager configuration and credentials, and verifies that the build leaves the manifest and lockfile unchanged. Original project files are never mounted or modified. Private-registry projects need a separately configured test environment.

Local compatibility checks cover an existing Nuxt 4.0.0 project with its original lockfile. The archived Nuxt 3.3.1 example fails with both the published Node-26 image and the updated image; its dependencies only declare Node 14–19 support. This update does not claim compatibility with that legacy example or with every consuming project's dependencies.

## Compatibility tests

Build and test each target architecture explicitly:

```sh
docker build --platform linux/arm64 -t local/prowect-nuxt:node26-arm64 .
PLATFORM=linux/arm64 sh ./run-tests.sh local/prowect-nuxt:node26-arm64 /path/to/nuxt-app

docker build --platform linux/amd64 -t local/prowect-nuxt:node26-amd64 .
PLATFORM=linux/amd64 sh ./run-tests.sh local/prowect-nuxt:node26-amd64 /path/to/nuxt-app
```

The optional application directory must contain a package-lock.json. Tests copy
the source without environment files or existing build output, build through the
image entrypoint, run the application's test script if present, and check SSR,
JavaScript/CSS assets, HTTP 404 and restart. Runtime containers have no network
access to external services. Test containers and derived images are removed.
Use `SMOKE_ROUTES='/ /login /register'`, `SMOKE_TEXT=Allsona` and
`SMOKE_STATIC=/images/allsona/logo.svg` for application-specific checks.
These smoke tests do not exercise authenticated backend workflows or browser hydration.

## CI security checks

GitHub Actions builds fresh AMD64 and ARM64 images with `--pull --no-cache`, runs the smoke tests on both architectures and the Nuxt production test on AMD64, and scans both images with Trivy 0.77.0. HIGH/CRITICAL findings appear as workflow warnings and in the job summary; JSON reports are retained as the `trivy-reports` artifact for 30 days. Findings are informational and do not block publication. Build, test and scanner execution errors fail the workflow, and unfixed vulnerabilities remain visible.

The workflow also runs daily at 04:17 UTC and can be started manually. Pull requests never log in to Docker Hub or publish images. Successful runs on `main` refresh `latest`; `v*` tags publish their corresponding version. These checks and scheduled rebuilds take effect once the workflow is committed and pushed.

## Getting started

Actually, you only need to run the Docker image and you can start right away.

**docker-compose-dev.yml**

```yml
version: '3'

services:
    nuxt:
        image: prowect/nuxt
        command: "npm run dev"
        volumes:
            - "./src:/app"
        ports:
            - "3000:3000"
            - "24678:24678"

```

**docker-compose-production.yml**

```yml
version: '3'

services:
    nuxt:
        image: prowect/nuxt
        restart: unless-stopped
        ports:
            - "3000:3000"
```

## Production tips

For using this image in production we suggest: building your own Docker image, using this one as a base image.

```Dockerfile
# BUILD
FROM prowect/nuxt as build

# copy your nuxt files to /app
COPY ./src /app

# automatic magic builds your Nuxt application with dependencies, etc.
RUN /main-entrypoint.sh build

# BUNDLE
FROM prowect/nuxt

# copy pre-built files to the new container (to start even faster)
COPY --from=build /app /app
```

First step is building the Nuxt application. Usually this is done on startup of the image anyway, but for performance reasons we should fully build it and start the container already fully built.
