// Link checker for the built site: fetches the page, collects every href/src/poster and checks
// that each local asset/anchor resolves (HTTP 2xx, or an element with that id for #anchors).
// External links are listed and checked with HEAD unless --offline.
// Usage: node scripts/check_links.mjs [baseUrl=http://localhost:3000] [--offline]
const base = process.argv.find((a) => a.startsWith("http")) ?? "http://localhost:3000";
const offline = process.argv.includes("--offline");
const html = await (await fetch(base)).text();
const urls = new Set([...html.matchAll(/\b(?:href|src|poster)="([^"]+)"/g)].map((m) => m[1].replaceAll("&amp;", "&")));
const ids = new Set([...html.matchAll(/\bid="([^"]+)"/g)].map((m) => m[1]));
let bad = 0;
for (const u of [...urls].sort()) {
  if (u.startsWith("#")) {
    const ok = u === "#" || ids.has(u.slice(1));
    console.log(`${ok ? "ok  " : "FAIL"} anchor ${u}`);
    bad += ok ? 0 : 1;
    continue;
  }
  if (u.startsWith("mailto:")) continue;
  const external = /^https?:\/\//.test(u) && !u.startsWith(base);
  if (external && offline) { console.log(`skip external ${u}`); continue; }
  const res = await fetch(new URL(u, base), { method: "HEAD", redirect: "follow" }).catch((e) => ({ ok: false, status: e.message }));
  console.log(`${res.ok ? "ok  " : "FAIL"} ${res.status} ${u}${res.headers?.get("content-length") ? ` (${res.headers.get("content-length")} bytes)` : ""}`);
  bad += res.ok ? 0 : 1;
}
console.log(bad ? `✘ ${bad} broken link(s)` : `✔ ${urls.size} links OK`);
process.exit(bad ? 1 : 0);
