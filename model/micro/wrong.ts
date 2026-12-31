// node model/micro/wrong.ts   puts one mistake at a time into a copy of the Blood code. Do the people's rules and scenes notice?
import { execFile } from "node:child_process";
import { cp, mkdir, mkdtemp, readFile, rm, writeFile } from "node:fs/promises";
import { homedir, tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("../..", import.meta.url)), blood = `${homedir()}/.blood/toolchains/v0.0.26/blood`;
const mistakes: ReadonlyArray<readonly [what: string, file: string, right: string, wrong: string]> = [
  ["letting go of the microphone key doesn't", "mapper", "let_go(mut m, id, mut out)\n            }\n        }", "()\n            }\n        }"],
  ["unplugging leaves Option down", "mapper", "for h in m.held { out.push(.Type { shortcut: h.shortcut, down: false }) }", ""],
  ["any key confirms", "mapper", "if m.buttons[i].control != Option.Some(id.clone()) { return }", ""],
  ["a shortcut is saved as soon as it is typed", "mapper", "m.editing = .Confirming { key: move k, shortcut }", "if button_at(m, k) is .Some(i) { m.buttons[i].shortcut = .Some(shortcut) }\n                out.push(.Save(m.buttons.clone()))\n                m.editing = .Confirming { key: move k, shortcut }"],
  ["the keyboard isn't given back", "mapper", "            out.push(.StopRecording)\n            if m.editing", "            if m.editing"],
  ["closing the window keeps the keyboard", "mapper", "if m.editing is .Recording { .. } { out.push(.StopRecording) }", ""],
  ["T3 Code's shortcuts go to any app", "mapper", "    if !now.t3_in_front {\n        out.push(.ShowT3)\n        return\n    }\n", ""],
  ["another app that comes forward is scrolled", "mapper", " || !now.t3_in_front {", " {"],
  ["the lights lag behind", "mapper", "if changed || again", "if again"],
  ["failed is green", "mapper", "c: 0xFF0000", "c: 0x00FF40"],
  ["agent keys open the next key's thread", "mapper", "m.keys[at].clone().map(", "m.keys[(at + 1) % 6].clone().map("],
  ["the lower keys are one off", "shortcut", "code: 18 + nth.to_u32()", "code: 18 + ((nth + 1) % 4).to_u32()"],
  ["a lower key only brings T3 Code forward", "mapper", "m.later = .Some(Later { shortcut, until_ms: now.ms + 2000 })", "()"],
  ["a lower key lands in a recording", "mapper", ".Recording { .. } | .Stuck { .. } => return\n    }", ".Recording { .. } | .Stuck { .. } => {}\n    }"],
  ["a lower key with another shortcut still shows a chat", "shortcut", "if b.goes != Goes.T3AtOnce || b.shortcut.is_none() { return .None }", ""],
  ["the lower keys show what is working", "threads", "if t.status != Status.Working { visible", "if true { visible"],
  ["the lower keys show the order you looked at them", "threads", "match b.returned.cmp(a.returned)", "match b.visited.cmp(a.visited)"],
  ["a dial twist runs through everything", "mapper", "now.ms <= at + 200", "now.ms <= at"],
  ["a thread is on two keys", "threads", "keys.push(visible.get_cloned(i))", "keys.push(visible.get_cloned(0))"],
  ["keys stay sticky when the sidebar moves", "threads", "keys.push(visible.get_cloned(i))", "let kept = if i + 2 < before.len() && before[i + 2].is_some() { before[i + 2].clone() } else { visible.get_cloned(i) }\n        keys.push(kept)"],
  ["finished comes before failed", "threads", ".Failed => 1, .Unread => 2", ".Failed => 2, .Unread => 1"],
  ["the dial stays on the open thread", "threads", "if Option.Some(t.id.clone()) != r.last && Option.Some(t.id.clone()) != open", "if t.id == \"\""],
  ["going back forgets the way forward", "threads", "        r.position -= 1\n", "        r.position -= 1\n        r.history.truncate(r.position + 1)\n"],
  ["new things don't count as new", "threads", "{ let _ = r.jumps.remove(t.id) }", "{}"],
  ["the stick can change its mind", "stick", "        .Scrolling => .Scroll(y)", "        .Scrolling => if x.abs() > y.abs() { .Forward } else { .Scroll(y) }"],
];

const run = (command: string, args: string[], env: Record<string, string> = {}, cwd = root) => new Promise<{ ok: boolean; out: string }>((done) =>
  execFile(command, args, { cwd, env: { ...process.env, ...env }, timeout: 60_000, maxBuffer: 1e8 }, (error, out, err) => done({ ok: !error, out: out + err })));
const place = await mkdtemp(join(tmpdir(), "mapper-wrong-"));
const left = [...mistakes.entries()], said: string[] = [];
let missed = 0;
await Promise.all(Array.from({ length: 3 }, async () => {
  for (let one = left.shift(); one; one = left.shift()) {
    const [nth, [what, file, right, wrong]] = one, copy = join(place, String(nth));
    await mkdir(copy);
    await cp(join(root, "blood"), copy, { recursive: true });
    const path = join(copy, "micro", `${file}.blood`), code = await readFile(path, "utf8");
    if (code.split(right).length !== 2) { said[nth] = `?  ${what}: that code is there ${code.split(right).length - 1} times`; missed++; continue; }
    await writeFile(path, code.replace(right, () => wrong));
    const built = await run(blood, ["--db", join(copy, "db"), "build", "app.main", "-o", join(copy, "mapper"), "--dev"], {}, copy);
    if (!built.ok) { said[nth] = `?  ${what}: it doesn't build\n${built.out.slice(0, 600)}`; missed++; continue; }
    const MAPPER = join(copy, "mapper");
    const [scenes, orders] = await Promise.all([run("node", ["model/micro/scenes.ts"], { MAPPER }), run("node", ["model/micro/orders.ts", "300"], { MAPPER, BRIEF: "1" })]);
    const which = scenes.out.split("\n").filter((line) => line.startsWith("✗")).length, rules = orders.out.split("\n").filter((line) => line.includes("✗")).map((line) => line.trim().slice(2).replace(/ +\(.*/, ""));
    if (scenes.ok && orders.ok) missed++;
    said[nth] = `${scenes.ok && orders.ok ? "✗ missed " : "✓ noticed"}  ${what.padEnd(48)} ${which} scenes, ${rules.length} rules${rules.length ? `: ${rules.join("; ")}` : ""}`;
  }
}));
console.log(said.join("\n"));
await rm(place, { recursive: true });
process.exit(missed ? 1 : 0);
