import { defineCloudflareConfig } from "@opennextjs/cloudflare";
import staticAssetsIncrementalCache from "@opennextjs/cloudflare/overrides/incremental-cache/static-assets-incremental-cache";

// Every page is either built once per deploy or rendered per request; nothing revalidates, so a read-only cache is enough.
export default defineCloudflareConfig({ incrementalCache: staticAssetsIncrementalCache });
