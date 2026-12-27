/** Worker entry: redirects, then the Next.js app built by OpenNext. */
import app from "../.open-next/worker.js";
import { redirectTarget } from "./redirects";

const HSTS = "max-age=63072000; includeSubDomains; preload";

const worker = {
  async fetch(request: Request, env: unknown, ctx: unknown): Promise<Response> {
    const target = redirectTarget(request.url);
    if (target) {
      return new Response(null, {
        status: 308,
        headers: { Location: target, "Strict-Transport-Security": HSTS },
      });
    }

    // Cloudflare appends to a client-sent X-Forwarded-For, so its first entry can be forged.
    // The booking rate limit reads that entry: replace the header with the address Cloudflare saw.
    const headers = new Headers(request.headers);
    const ip = headers.get("cf-connecting-ip");
    if (ip) headers.set("x-forwarded-for", ip);
    else headers.delete("x-forwarded-for");

    const upstream = await app.fetch(new Request(request, { headers }), env, ctx);
    const response = new Response(upstream.body, upstream);
    // OpenNext marks prerendered pages "s-maxage=1 year". Browsers must re-check them, or a price change could go unseen.
    if (response.headers.get("cache-control")?.startsWith("s-maxage")) {
      response.headers.set("Cache-Control", "public, max-age=0, must-revalidate");
    }
    // File names under /_next/static contain a content hash.
    if (response.ok && new URL(request.url).pathname.startsWith("/_next/static/")) {
      response.headers.set("Cache-Control", "public, max-age=31536000, immutable");
    }
    if (!response.headers.has("strict-transport-security")) response.headers.set("Strict-Transport-Security", HSTS);
    if (new URL(request.url).hostname.endsWith(".workers.dev")) response.headers.set("X-Robots-Tag", "noindex");
    return response;
  },
};

export default worker;
