/**
 * Writes the data the iPhone app carries (ios/Resources/zips.txt and guide.json) from the site's own data, so the app and the
 * site say the same thing. Run from apps/app: npx tsx ../../ios/scripts/build-data.mts
 */
import { readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { FREEZE_PREVENTION, SITUATIONS } from "../../apps/shared/data/situations";
import { SOURCES } from "../../apps/shared/data/sources";
import { CLAIM_RULES, CLAIM_RULES_READ_ON } from "../../apps/shared/data/claim-deadlines";

const here = dirname(fileURLToPath(import.meta.url));
const shared = join(here, "../../apps/shared/data/places");
const out = join(here, "../Resources");
const json = <T,>(p: string): T => JSON.parse(readFileSync(p, "utf8")) as T;

// ZIP code | latitude | longitude | state | town (the site's own town the ZIP code mostly lies in, else empty)
const zips = json<Record<string, [string, number, number]>>(join(shared, "zips.json"));
// Shared with Android, the house calendar and home watch. Use a residential
// center only where it was checked against both ZIP and county boundaries.
const residential = json<Record<string, [string, number, number]>>(join(shared, "forecast-points.json"));
const counties = new Map(json<[string, string, string, string][]>(join(shared, "county-index.json")).map((c) => [c[0], { name: c[2], state: c[3] }]));
const cityZips = json<Record<string, [string, number][]>>(join(shared, "city-zips.json"));
const { CITIES } = await import("../../apps/shared/data/cities");
const names = new Map(CITIES.map((c) => [c.slug, c.name]));
const town = new Map<string, { name: string; share: number }>();
for (const [slug, rows] of Object.entries(cityZips)) {
  for (const [zip, share] of rows) {
    const had = town.get(zip);
    if (!had || share > had.share) town.set(zip, { name: names.get(slug) ?? "", share });
  }
}
const lines: string[] = [];
for (const [zip, baseline] of Object.entries(zips)) {
  const row = residential[zip] ?? baseline;
  const county = counties.get(row[0]);
  if (!county) continue;
  lines.push([zip, row[1].toFixed(3), row[2].toFixed(3), county.state, town.get(zip)?.name || county.name].join("|"));
}
const zipText = lines.sort().join("\n") + "\n";
writeFileSync(join(out, "zips.txt"), zipText);
writeFileSync(join(here, "../../android/app/src/main/assets/zips.txt"), zipText);

const situation = (slug: string) => SITUATIONS.find((s) => s.slug === slug)!;
const publisher = (key: keyof typeof SOURCES) => {
  const s = SOURCES[key] as { title: string; provider?: string; readOn: string };
  return { title: s.title, provider: s.provider ?? "", readOn: s.readOn };
};
const costs = (slug: string) =>
  situation(slug).lines.map((l) => ({ label: l.label, low: l.low, high: l.high ?? null, avg: l.avg ?? null, unit: l.unit ?? null, source: publisher(l.source).provider }));
const burst = situation("burst-pipe");
const frozen = situation("frozen-pipes");
writeFileSync(
  join(out, "guide.json"),
  JSON.stringify({
    prevention: FREEZE_PREVENTION.steps,
    burst: { steps: burst.firstHour, costs: costs("burst-pipe"), insurance: burst.insurance.words },
    frozen: { steps: frozen.firstHour, costs: costs("frozen-pipes"), insurance: frozen.insurance.words },
    rulesReadOn: CLAIM_RULES_READ_ON,
    rules: CLAIM_RULES.map((r) => ({
      state: r.state,
      reply: r.reply && { n: r.reply.n, unit: r.reply.unit, from: r.reply.from, cite: r.reply.cite },
      decide: r.decide && { n: r.decide.n, unit: r.decide.unit, from: r.decide.from, cite: r.decide.cite },
      pay: r.pay && { n: r.pay.n, unit: r.pay.unit, from: r.pay.from, cite: r.pay.cite },
      department: { name: r.department.name, phone: r.department.phone },
      note: r.note,
    })),
  }),
);
console.log(lines.length, "ZIP codes", CLAIM_RULES.length, "states");
