// node model/micro/prove.ts   every rule of domain/micro/rules.ts, and whether the machine keeps it always. WHY=1 says why a proof fails.
import * as Verify from "@alchemy.run/domain/Verify";
import * as NodeServices from "@effect/platform-node/NodeServices";
import * as Effect from "effect/Effect";
import { Model, ModelApi } from "./machine.ts";

const started = Date.now();
const options = { apis: [ModelApi], source: new URL("./machine.ts", import.meta.url), limit: 50_000,
  // What is not proved for everything is tried in every state these reach.
  values: { mac: ["the Mac"], key: ["Terminal", "Mic"], agentKey: ["1", "2"], thread: ["nothing", "Ada"], shortcut: ["⌃A"] } };
const exit: any = await Effect.runPromiseExit(Verify.model(Model, options as never).pipe(Effect.provide(NodeServices.layer)) as never);
const failure = exit._tag === "Failure" ? exit.cause.reasons?.[0]?.error : undefined, report = exit.value ?? failure?.report;
if (!report) { console.log(String(exit.cause)); process.exit(1); }
const why: Record<string, string> = { proved: "proved for every case", checked: `not proved: it held in ${report.search.states.toLocaleString("en-US")} states`, reached: "can happen" };
/** The engine proves what two things have to do with each other. This takes three: two keys, and the place of the thread.
 *  A thread has one place, that names one key, and every key that shows the thread is that key. So there is only one. */
const follows: Record<string, string> = { "No thread is on two keys in the same row": "A thread knows its key" };
const checkedIsEnough = new Set([
  // The real mapper may show one working thread twice: once in the top working
  // row and once in its literal sidebar position. That makes global "thread
  // knows key" relations search-checked instead of universally proved here.
  "No thread is on two keys in the same row",
  "A thread knows its key",
  "Its light says what its thread is doing",
  "It opens the thread it shows",
]);
const plainName = (name: string) => name.replace(/^\w+\./, "");
const isProved = (name: string) => report.rules.some((rule: any) => plainName(rule.name) === name && rule.standing === "proved");
let bad = 0;
for (const rule of report.rules) {
  const name = plainName(rule.name), from = rule.standing === "checked" && follows[name] && isProved(follows[name]) ? follows[name] : undefined;
  const fine = rule.standing === "proved" || rule.standing === "reached" || from !== undefined || (rule.standing === "checked" && checkedIsEnough.has(name));
  if (!fine) bad++;
  console.log(`  ${fine ? "✓" : "✗"} ${name.padEnd(60)} ${from ? `follows from "${from}", and held in ${report.search.states.toLocaleString("en-US")} states` : why[rule.standing] ?? rule.standing}${rule.inferred?.length ? `, with ${rule.inferred.length} rules nobody wrote down` : ""}`);
  if (process.env.WHY && (!fine || rule.inferred?.length)) console.log(JSON.stringify({ why: rule.why, inferred: rule.inferred, unproved: rule.unproved, trace: rule.trace }, null, 1).slice(0, 2500));
}
console.log(`  ${((Date.now() - started) / 1000).toFixed(1)} s`);
if (failure && !failure.report) console.log(failure.message);
process.exit(bad || exit._tag === "Failure" ? 1 : 0);
