// node model/micro/orders.ts [orders]   somebody does everything in every order, on the app's own code, and the rules of
// domain/micro/rules.ts must hold after each step. What breaks one is cut down to the shortest story that still does.
import { canHappen } from "../../domain/micro/rules.ts";
import { look } from "./broken.ts";
import { App, Desk } from "./desk.ts";

const orders = Number(process.argv[2] ?? 4000), started = Date.now();
const random = (seed: number) => () => { seed = seed + 0x6d2b79f5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
const doings = ["needs you", "failed", "finished", "is working", "is idle"], keys = ["Browser", "Terminal", "Settle", "New", "Mic", "Codex"], chats = [3, 4, 5, 6].map((nth) => `agent key ${nth}`), names = ["Ada", "Bob", "Cid", "Dan", "Eve", "Fay", "Gus", "Hal"];
const story = (seed: number) => {
  const next = random(seed), pick = <A>(list: ReadonlyArray<A>) => list[Math.floor(next() * list.length)]!;
  const threads = Object.fromEntries(names.filter(() => next() < 0.6).map((name) => [name, `${next() < 0.3 ? "pinned, " : ""}${pick(doings)}`]));
  const key = () => pick(next() < 0.5 ? ["Mic", "Terminal"] : keys);
  const any = () => next() < 0.25 ? pick(chats) : key();
  const does: Array<() => string> = [
    () => `press ${key()}`, () => `press ${key()}`, () => `press ${key()}`, () => `let go of ${key()}`, () => `let go of ${key()}`, () => `press agent key ${1 + Math.floor(next() * 6)}`,
    () => pick(["turn the dial right", "turn the dial left", "press the dial", "twist the dial right"]), () => `push the stick ${pick(["up", "down", "left", "right"])}`,
    () => pick(["let go of the stick", "roll the stick around"]), () => `click ${any()} in the window`, () => `click ${any()} in the window`, () => `type ${pick(["⌃A", "⌥B", "⌃A", "Escape"])}`, () => `type ${pick(["⌃A", "⌥B"])}`,
    () => pick(["click Clear", "close the window"]), () => pick(["T3 Code comes forward", "another app comes forward"]), () => pick(["unplug the Micro", "plug the Micro in", "plug the Micro in"]),
    () => `${pick(names)}: ${pick(doings)}`, () => `${pick(names)} is settled`,
  ];
  // Now and then somebody records a shortcut, or nearly does.
  const record = () => { const mine = any(); return [`click ${mine} in the window`, `type ${pick(["⌃A", "⌥B"])}`, `press ${next() < 0.7 ? mine : any()}`].flatMap((step) => next() < 0.15 ? [] : next() < 0.15 ? [pick(does)(), step] : [step]); };
  return { threads, steps: Array.from({ length: 4 + Math.floor(next() * 32) }, () => next() < 0.12 ? record() : [pick(does)()]).flat() };
};
type Story = ReturnType<typeof story>;
const judge = async (app: App, { threads, steps }: Story) => {
  const desk = new Desk(app), told: string[] = [];
  try { await desk.start(threads); for (const step of steps) told.push(`${step.padEnd(34)} ${(await desk.does(step)).join(", ")}`); } catch (error) { return { told, broken: [String(error)], happened: [], facts: 0 }; }
  return { told, ...look(desk.facts), facts: desk.facts.flat().length };
};

const found = new Map<string, { count: number; story: Story }>(), happened = new Set<string>();
let facts = 0, seed = 0;
await Promise.all(Array.from({ length: 6 }, async () => {
  let app = new App();
  while (seed < orders) {
    const one = story(++seed), seen = await judge(app, one);
    facts += seen.facts;
    for (const name of seen.happened) happened.add(name);
    for (const rule of seen.broken) { const known = found.get(rule); if (!known || one.steps.length < known.story.steps.length) found.set(rule, { count: (known?.count ?? 0) + 1, story: one }); else known.count++; }
    if (seen.broken.some((rule) => rule.startsWith("Error"))) app = new App();
  }
  app.close();
}));
console.log(`${orders.toLocaleString("en-US")} random orders, ${facts.toLocaleString("en-US")} facts, ${((Date.now() - started) / 1000).toFixed(1)} s`);
const never = Object.keys(canHappen).filter((name) => !happened.has(name));
for (const name of never) console.log(`\n  ✗ It never happened: ${name}`);
for (const [rule, one] of found) {
  console.log(`\n  ✗ ${rule}   (${one.count}×)`);
  if (process.env.BRIEF) continue;
  const app = new App();
  for (let shorter = true; shorter;) {
    shorter = false;
    for (let at = one.story.steps.length - 1; at >= 0; at--) { const without = { ...one.story, steps: one.story.steps.filter((_, index) => index !== at) }; if ((await judge(app, without)).broken.includes(rule)) { one.story = without; shorter = true; } }
  }
  for (const line of (await judge(app, one.story)).told) console.log(`      ${line}`);
  app.close();
}
if (!found.size && !never.length) console.log("  ✓ every rule held");
process.exit(found.size || never.length ? 1 : 0);
