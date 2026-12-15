# Build from the repository root:
#   docker build -f .website/Dockerfile .

FROM dart:stable AS wasm_build

WORKDIR /repo

COPY pubspec.yaml pubspec.lock* ./
RUN dart pub get

COPY lib ./lib
COPY tool/wasm_demo ./tool/wasm_demo

RUN mkdir -p /wasm_out && \
    dart compile wasm --no-source-maps tool/wasm_demo/main.dart -o /wasm_out/acanthis_demo.wasm

FROM node:20 AS build

WORKDIR /app

COPY .website/package.json .

RUN npm install

COPY .website .
COPY --from=wasm_build /wasm_out /app/public/wasm

RUN npm run docs:build

FROM nginx:alpine AS md_only

WORKDIR /app

COPY .website .

RUN mkdir -p /md_only && \
    find . -path ./node_modules -prune -o -path ./.vitepress -prune -o -type f -name "*.md" -print | while read filepath; do \
        mkdir -p /md_only/$(dirname "$filepath") && \
        cp "$filepath" /md_only/"$filepath"; \
    done

FROM nginx:alpine

COPY .website/nginx.conf /etc/nginx/nginx.conf

COPY --from=md_only /md_only /usr/share/nginx/html
COPY --from=build /app/.vitepress/dist /usr/share/nginx/html

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]
