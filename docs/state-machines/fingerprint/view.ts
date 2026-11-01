export const title = "Live log fingerprint policy";
export const state = (v: Record<string, any>) => ({
  empty: "No head evidence",
  provisional: "Short head: exact prefix",
  stable: "Full head: frozen",
  legacy: "Legacy: unknown length, full match only",
}[v.phase]);
export const step = (action: string) => action === "Refresh"
  ? "read current head [empty or provisional]"
  : "compare archive using saved evidence";
