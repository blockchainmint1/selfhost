# Builds one app's repo (TanStack Start) into a plain Node server.
# Used by stack/compose.yml with the app checkout as build context.
FROM oven/bun:1 AS build
WORKDIR /app
COPY . .
RUN bun install --frozen-lockfile

# Public values baked into the browser bundle.
ARG VITE_SUPABASE_URL
ARG VITE_SUPABASE_PUBLISHABLE_KEY
ARG VITE_SUPABASE_PROJECT_ID
ENV VITE_SUPABASE_URL=$VITE_SUPABASE_URL \
    VITE_SUPABASE_PUBLISHABLE_KEY=$VITE_SUPABASE_PUBLISHABLE_KEY \
    VITE_SUPABASE_PROJECT_ID=$VITE_SUPABASE_PROJECT_ID \
    SUPABASE_URL=$VITE_SUPABASE_URL \
    SUPABASE_PUBLISHABLE_KEY=$VITE_SUPABASE_PUBLISHABLE_KEY

# The commit this image is built from. bin/up passes it from the checkout; an app
# that reads BUILD_ID at build time serves it as its build marker, so anyone can
# check which commit a site runs. Empty when the checkout is not a git repository.
ARG BUILD_ID
ENV BUILD_ID=$BUILD_ID

# Lovable's build config targets Cloudflare by default; this switches it to Node.
# "vite build" is called directly so mobile-only post-build steps are skipped.
ENV NITRO_PRESET=node-server
RUN bunx vite build

# The build sometimes leaves a package outside the server bundle without
# packing it alongside (seen with "ws"). The final image has no node_modules,
# so the server would fail on its first request. Copy in whatever is missing.
RUN cat > /tmp/fill-missing.mjs <<'FILL_MISSING'
import fs from "node:fs";
import path from "node:path";
const out = ".output/server", dest = path.join(out, "node_modules");
// Node's own modules, written out because Bun's list also names packages it bundles itself (such as ws).
const builtin = new Set(("assert async_hooks buffer child_process cluster console constants crypto dgram " +
  "diagnostics_channel dns domain events fs http http2 https inspector module net os path perf_hooks process " +
  "punycode querystring readline repl stream string_decoder sys timers tls trace_events tty url util v8 vm " +
  "wasi worker_threads zlib").split(" "));
const files = [];
(function walk(d) {
  for (const e of fs.readdirSync(d, { withFileTypes: true })) {
    if (e.name === "node_modules") continue;
    const f = path.join(d, e.name);
    if (e.isDirectory()) walk(f); else if (/\.(mjs|js|cjs)$/.test(e.name)) files.push(f);
  }
})(out);
const wanted = new Set();
// Only imports resolved when the server starts; ones loaded on demand are left alone.
const re = /(?:\bfrom\s*|\bimport\s*)["']([^"'\s]+)["']/g;
for (const f of files) for (const m of fs.readFileSync(f, "utf8").matchAll(re)) {
  const spec = m[1];
  if (/^(\.|\/|node:|#|data:|https?:)/.test(spec)) continue;
  const name = spec.startsWith("@") ? spec.split("/").slice(0, 2).join("/") : spec.split("/")[0];
  if (!builtin.has(name) && /^(@[a-z0-9._-]+\/)?[a-z0-9._-]+$/.test(name)) wanted.add(name);
}
const done = new Set();
function add(name, from) {
  if (done.has(name)) return;
  done.add(name);
  if (fs.existsSync(path.join(dest, name, "package.json"))) return;
  let src = null;
  for (let d = from; ; d = path.dirname(d)) {
    const c = path.join(d, "node_modules", name);
    if (fs.existsSync(path.join(c, "package.json"))) { src = fs.realpathSync(c); break; }
    if (d === path.dirname(d)) break;
  }
  if (!src) return; // not a real package (text that only looked like an import)
  fs.cpSync(src, path.join(dest, name), { recursive: true, dereference: true });
  console.log("added to server bundle:", name);
  const pkg = JSON.parse(fs.readFileSync(path.join(src, "package.json"), "utf8"));
  for (const dep of Object.keys(pkg.dependencies ?? {})) add(dep, src);
}
for (const name of wanted) add(name, process.cwd());
FILL_MISSING
RUN bun /tmp/fill-missing.mjs

# The app runs behind the proxy, which is the only thing that can reach it. Tell
# the server to believe the proxy when it says a request arrived over HTTPS;
# otherwise the app builds http:// links to itself (sign-in return addresses,
# webhooks) and marks cookies as insecure.
RUN cat > /tmp/trust-proxy.mjs <<'TRUST_PROXY'
import fs from "node:fs";
const f = ".output/server/index.mjs";
const src = fs.readFileSync(f, "utf8");
const out = src.replace(/\bserve\(\{(\s*)port,/, "serve({$1trustProxy: true,$1port,");
if (out === src) { console.log("WARNING: could not switch on proxy trust; the app will see http:// addresses"); }
else { fs.writeFileSync(f, out); console.log("proxy trust switched on"); }
TRUST_PROXY
RUN bun /tmp/trust-proxy.mjs

FROM node:22-slim
WORKDIR /app
ARG BUILD_ID
ENV NODE_ENV=production BUILD_ID=$BUILD_ID
LABEL org.opencontainers.image.revision=$BUILD_ID
COPY --from=build /app/.output ./.output
USER node
EXPOSE 3000
CMD ["node", ".output/server/index.mjs"]
