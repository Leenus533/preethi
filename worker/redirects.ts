export const APEX = "preethi.co.uk";
const REDIRECT_HOSTS = new Set([`www.${APEX}`, `tuition.${APEX}`]);

/** Where a request must be redirected (other hostnames to the apex, http to https), or null to serve it. */
export function redirectTarget(rawUrl: string): string | null {
  const url = new URL(rawUrl);
  if (url.hostname === "localhost" || url.hostname === "127.0.0.1") return null;
  const wrongHost = REDIRECT_HOSTS.has(url.hostname);
  if (!wrongHost && url.protocol === "https:") return null;
  if (wrongHost) url.hostname = APEX;
  url.protocol = "https:";
  return url.href;
}
