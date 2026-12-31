// A desk with nothing real on it but the app's own Blood code: a Micro, a keyboard, T3 Code and another app.
// It does what somebody does, shows the app what it would hear, and writes down what comes of it: for the
// scenes in their words, and for the rules as facts. What it knows about the desk it never asks the app.
import { spawn, type ChildProcessWithoutNullStreams } from "node:child_process";
import { createInterface } from "node:readline";
import { fileURLToPath } from "node:url";
import { dark, nothing, type Doing } from "../../domain/micro/words.ts";

export const binary = process.env.MAPPER ?? fileURLToPath(new URL("../../.build/Codex Micro Mapper.app/Contents/MacOS/Codex Micro Mapper", import.meta.url));

/** The app itself, as `mapper --play`. */
export class App {
  #child: ChildProcessWithoutNullStreams; #asked: Array<{ yes: (line: string) => void; no: (error: Error) => void }> = [];
  constructor(path = binary) {
    this.#child = spawn(path, ["--play"]);
    createInterface({ input: this.#child.stdout }).on("line", (line) => this.#asked.shift()?.yes(line));
    const end = (error: Error) => { for (const { no } of this.#asked.splice(0)) no(error); };
    let said = "";
    this.#child.stderr.on("data", (text) => { said += text; });
    this.#child.on("error", end).on("exit", (code) => end(new Error(`the app ended (${code}) ${said.trim()}`)));
    this.#child.stdin.on("error", end);
  }
  ask(line: string): Promise<any> {
    return new Promise<string>((yes, no) => { this.#asked.push({ yes, no }); this.#child.stdin.write(`${line}\n`); }).then((answer) => JSON.parse(answer));
  }
  close() { this.#child.stdin.end(); }
}

type DoingNow = typeof Doing.Type;
export type Fact = { readonly aggregate: "Key" | "Mac" | "AgentKey"; readonly id: string; readonly event: { readonly _tag: string; readonly [field: string]: unknown } };
const controls = { Browser: "ACT06", Terminal: "ACT07", Settle: "ACT08", New: "ACT09", Mic: "ACT10", Codex: "ACT12",
  "agent key 3": "AG02", "agent key 4": "AG03", "agent key 5": "AG04", "agent key 6": "AG05" } as const;
const saved: Record<string, string> = { browser: "Browser", terminal: "Terminal", settle: "Settle", new: "New", mic: "Mic", codex: "Codex", chat1: "agent key 3", chat2: "agent key 4", chat3: "agent key 5", chat4: "agent key 6" };
const status: Record<DoingNow, string> = { "needs you": "NeedsYou", failed: "Failed", finished: "Unread", "is working": "Working", "is idle": "Idle" };
const angles = { right: 0, down: 0.25, left: 0.5, up: 0.75 } as const;

const glyphs = [["⌃", 0x40000], ["⌥", 0x80000], ["⇧", 0x20000], ["⌘", 0x100000]] as const;
const codes: Record<string, number> = { A: 0, S: 1, B: 11, 1: 18, 2: 19, 3: 20, 4: 21, "]": 30, "[": 33, J: 38, K: 40, N: 45, Return: 36 };
type Shortcut = { readonly code: number; readonly mods: number };
const nameOf = ({ code, mods }: Shortcut) => code === 58 ? "⌥" : glyphs.filter(([, bit]) => mods & bit).map(([glyph]) => glyph).join("") + (Object.keys(codes).find((name) => codes[name] === code) ?? `key ${code}`);
const shortcutOf = (name: string): Shortcut => ({ code: codes[name.at(-1)!]!, mods: glyphs.reduce((all, [glyph, bit]) => name.includes(glyph) ? all | bit : all, 0) });
const lightOf = ({ c, b, e }: { c: number; b: number; e: number }) => b === 0 ? "off" :
  `${({ 0xff7a00: "orange", 0xff0000: "red", 0x00ff40: "green", 0x0060ff: "blue", 0xffffff: "white" } as Record<number, string>)[c]}`.replace(/^/, b < 0.5 ? "dim " : "") + (e === 6 ? ", breathing" : "");

export class Desk {
  readonly facts: Fact[][] = [];
  #app: App; #ms = 1000; #front = "T3 Code"; #threads: Array<{ name: string; pin?: string; doing: DoingNow; visited: number; returned: number }> = []; #clock = 100;
  #plugged = true; #lights: string[] = Array(6).fill("off"); #shown: string[] = []; #keys: string[] = Array(6).fill(nothing); #fingers = new Set<string>(); #held: Array<{ key: string; name: string }> = [];
  #jumping?: number; #recordingFor?: string; #typed?: { key: string; name: string }; #chosen?: string; #taken = false; #shortcuts: Record<string, string> = { Browser: "⇧⌘J", Terminal: "⌘J", Settle: "⇧⌘S", New: "⌘N", Mic: "⌥", Codex: "Return", "agent key 3": "⌘1", "agent key 4": "⌘2", "agent key 5": "⌘3", "agent key 6": "⌘4" }; #now: Fact[] = []; #comes: string[] = [];
  constructor(app: App) { this.#app = app; }

  async start(threads: Readonly<Record<string, string>> = {}) {
    await this.#app.ask("new");
    const names = Object.keys(threads);
    names.forEach((name, at) => this.#set(name, threads[name]!, names.length - at, `p${at}`));
    this.#fact("Mac", "the Mac", "CameForward", { app: this.#front });
    await this.#hear({ Connected: { yes: true } });
    await this.#rest();
    this.#comes = [];
  }
  /** What the six agent keys show. */
  get keys() { return this.#keys; }

  /** Does it, and tells what came of it. */
  async does(what: string): Promise<string[]> {
    this.#comes = [];
    this.#ms += 1000;
    const after: Array<() => void> = [];
    await this.#one(what, after);
    for (const then of after) then();
    await this.#rest();
    return this.#comes;
  }

  async #one(what: string, after: Array<() => void>) {
    const [first = "", second = ""] = what.split(" ");
    let match;
    if ((match = /^press agent key ([12])$/.exec(what))) { if (this.#plugged) await this.#tap(`AG0${Number(match[1]) - 1}`, Number(match[1]) - 1); }
    else if ((match = /^press (agent key (\d))$/.exec(what))) {
      if (!this.#plugged) return;
      const key = match[1] as keyof typeof controls;
      this.#jumping = Number(match[2]) - 1;
      await this.#press(key);
      // What waits for T3 Code to come forward doesn't wait for the next poll.
      await this.#hear("Frame");
      this.#fingers.delete(key);
      await this.#hear({ Key: { id: controls[key], down: false } }, key);
      this.#fact("Key", key, "LetGo");
    }
    else if (what === "press the dial") { if (this.#plugged) await this.#tap("ENC_CLK"); }
    else if (what.startsWith("turn the dial")) { if (this.#plugged) await this.#hear({ Key: { id: what.endsWith("right") ? "ENC_CW" : "ENC_CC", down: true } }); }
    else if (what === "twist the dial right") { for (let tick = 0; tick < 5 && this.#plugged; tick++) { this.#ms += 30; await this.#hear({ Key: { id: "ENC_CW", down: true } }); } }
    else if (first === "press") {
      const key = second as keyof typeof controls;
      if (!this.#plugged) return;
      if (this.#fingers.has(key)) await this.does(`let go of ${key}`);
      await this.#press(key);
    } else if (what.startsWith("let go of the stick")) { if (this.#plugged) await this.#hear({ Stick: { angle: 0, distance: 0 } }); }
    else if (what.startsWith("let go of")) {
      const key = what.slice(10) as keyof typeof controls;
      if (!this.#fingers.delete(key)) return;
      after.push(() => this.#fact("Key", key, "LetGo"));
      await this.#hear({ Key: { id: controls[key], down: false } }, key);
    } else if (what.startsWith("push the stick")) { if (this.#plugged) await this.#hear({ Stick: { angle: angles[what.slice(15) as keyof typeof angles], distance: 1 } }); }
    else if (what === "roll the stick around") { for (let at = 0; at < 8 && this.#plugged; at++) await this.#hear({ Stick: { angle: at / 8, distance: 0.9 } }); }
    else if (what.endsWith(" in the window")) {
      const key = what.slice(6, -14);
      const was = this.#recordingFor, again = this.#chosen === key;
      this.#typed = undefined;
      this.#chosen = again ? undefined : key;
      this.#recordingFor = again ? undefined : key;
      if (!again) this.#fact("Mac", "the Mac", "RecordingBegan", { key });
      else if (was) after.push(() => this.#fact("Mac", "the Mac", "RecordingEnded"));
      await this.#hear({ ClickedKey: { key: Object.keys(saved).find((id) => saved[id] === key) } });
    } else if (what === "click Clear" || what === "close the window") {
      if (what === "click Clear" && !this.#chosen) return;
      this.#stop(after);
      await this.#hear(what === "click Clear" ? "Clear" : "Cancel");
    } else if (first === "type") {
      // Only while the app has the keyboard does it hear any of this.
      if (!this.#taken) return;
      const key = this.#recordingFor;
      if (second === "Escape") { this.#stop(after); await this.#hear("Cancel"); return; }
      if (this.#recordingFor) after.push(() => this.#fact("Mac", "the Mac", "RecordingEnded"));
      this.#recordingFor = undefined;
      if (key) this.#typed = { key, name: second };
      await this.#hear({ Recorded: { shortcut: shortcutOf(second) } });
    } else if (what.endsWith(" comes forward")) { this.#front = what.slice(0, -14); this.#fact("Mac", "the Mac", "CameForward", { app: this.#front }); }
    else if (what === "unplug the Micro") {
      if (!this.#plugged) return;
      this.#plugged = false;
      for (const key of this.#fingers) after.push(() => this.#fact("Key", key, "LetGo"));
      this.#fingers.clear();
      await this.#hear({ Connected: { yes: false } });
    } else if (what === "plug the Micro in") { if (!this.#plugged) { this.#plugged = true; this.#lights = Array(6).fill("off"); await this.#hear({ Connected: { yes: true } }); } }
    else if (what.endsWith(" is settled")) this.#threads = this.#threads.filter(({ name }) => name !== what.slice(0, -11));
    else if ((match = /^(\w+): (.+)$/.exec(what))) this.#set(match[1]!, match[2]!);
    else throw new Error(`Nobody can "${what}"`);
  }

  #stop(after: Array<() => void>) {
    if (this.#recordingFor) after.push(() => this.#fact("Mac", "the Mac", "RecordingEnded"));
    this.#recordingFor = this.#typed = this.#chosen = undefined;
  }
  #set(name: string, words: string, visited?: number, place = "q") {
    const doing = words.replace("pinned, ", "") as DoingNow, known = this.#threads.find((thread) => thread.name === name);
    if (known) {
      if (doing !== known.doing && ["is working", "finished", "failed"].includes(doing)) known.returned = ++this.#clock;
      known.doing = doing;
    } else this.#threads.push({ name, doing, visited: visited ?? ++this.#clock, returned: visited ?? this.#clock, ...(words.startsWith("pinned") ? { pin: `${place}${name}` } : {}) });
  }
  /** T3 Code's own sidebar, for ⌘1 to ⌘4: pinned ones, then what returned last, without what is working. */
  get #sidebar() {
    const pinned = this.#threads.filter(({ pin }) => pin).sort((a, b) => a.pin! < b.pin! ? -1 : 1);
    return [...pinned, ...this.#threads.filter(({ pin, doing }) => !pin && doing !== "is working").sort((a, b) => b.returned - a.returned)];
  }
  #see(thread?: { doing: DoingNow; visited: number }) {
    if (!thread) return;
    thread.visited = ++this.#clock;
    if (thread.doing === "finished" || thread.doing === "failed") thread.doing = "is idle";
  }
  async #press(key: keyof typeof controls) {
    this.#fingers.add(key);
    this.#fact("Key", key, "Pressed");
    if (this.#typed?.key === key) { this.#fact("Key", key, "Confirmed", { shortcut: this.#typed.name }); this.#typed = this.#chosen = undefined; }
    await this.#hear({ Key: { id: controls[key], down: true } }, key);
  }
  async #tap(id: string, agentKey?: number) {
    this.#jumping = agentKey;
    await this.#hear({ Key: { id, down: true } }, undefined, agentKey);
    await this.#hear({ Key: { id, down: false } });
  }
  #fact(aggregate: Fact["aggregate"], id: string, _tag: string, fields: object = {}) { this.#now.push({ aggregate, id, event: { _tag, ...fields } }); }
  #forward() { if (this.#front === "T3 Code") return false; this.#front = "T3 Code"; this.#fact("Mac", "the Mac", "CameForward", { app: "T3 Code" }); return true; }

  /** The app polls T3 Code, scrolls if it wants to, and then everything is quiet. */
  async #rest() {
    const threads = () => this.#threads.map(({ name, pin, doing, visited, returned }) => ({ id: name, title: name, pin: pin ?? null, status: status[doing], visited: String(visited).padStart(6, "0"), returned: String(returned).padStart(6, "0") }));
    await this.#hear({ Threads: { all: threads() } });
    const seen = await this.#hear("Frame");
    this.#keys = seen.keys.map((id: string | null) => id ?? nothing);
    this.#keys.forEach((thread, at) => {
      const doing = this.#threads.find(({ name }) => name === thread)?.doing ?? "is idle", light = this.#plugged ? this.#lights[at]! : dark, shown = `${thread} ${doing} ${light}`;
      if (this.#shown[at] !== shown) this.#fact("AgentKey", `${at + 1}`, "Shows", { thread, doing, light });
      this.#shown[at] = shown;
    });
    this.facts.push(this.#now.splice(0));
  }

  async #hear(heard: unknown, key?: string, agentKey?: number): Promise<any> {
    const seen = await this.#app.ask(JSON.stringify({ now: { ms: this.#ms, t3_in_front: this.#front === "T3 Code" }, heard }));
    if (!seen) throw new Error(`The app didn't understand ${JSON.stringify(heard)}`);
    const all: any[] = seen.did;
    for (let at = 0; at < all.length; at++) {
      const did = all[at], next = all[at + 1];
      if (did === "ShowT3") { if (this.#forward()) this.#comes.push("T3 Code comes forward"); }
      else if (did === "Record") { this.#taken = true; this.#fact("Mac", "the Mac", "KeyboardTaken"); }
      else if (did === "StopRecording") { if (this.#taken) this.#fact("Mac", "the Mac", "KeyboardGivenBack"); this.#taken = false; }
      else if (did.OpenThread) {
        const { id } = did.OpenThread, thread = this.#threads.find(({ name }) => name === id);
        if (agentKey !== undefined) this.#fact("AgentKey", `${agentKey + 1}`, "Opened", { thread: id });
        this.#comes.push(`${id} opens`);
        this.#forward();
        // Now you have seen it.
        this.#see(thread);
      } else if (did.Type) {
        const name = nameOf(did.Type.shortcut);
        if (did.Type.down && next?.Type && !next.Type.down && nameOf(next.Type.shortcut) === name) {
          at++;
          this.#fact("Mac", "the Mac", "SentToT3", { arrivedIn: this.#front });
          this.#comes.push(`${this.#front} gets ${name}`);
          const nth = /^⌘([1-4])$/.exec(name)?.[1];
          if (nth && this.#front === "T3 Code") {
            const thread = this.#sidebar[Number(nth) - 1];
            if (thread && this.#jumping !== undefined) this.#fact("AgentKey", `${this.#jumping + 1}`, "Opened", { thread: thread.name });
            this.#see(thread);
          }
        } else if (did.Type.down) {
          this.#held.push({ key: key ?? "nobody", name });
          this.#fact("Key", key ?? "nobody", "WentDown");
          this.#comes.push(`${name} goes down`);
        } else {
          const mine = this.#held.findIndex((held) => held.name === name && (!key || held.key === key));
          this.#fact("Key", mine < 0 ? key ?? "nobody" : this.#held[mine]!.key, "CameUp");
          if (mine >= 0) this.#held.splice(mine, 1);
          this.#comes.push(`${name} comes up`);
        }
      } else if (did.Scroll) {
        this.#fact("Mac", "the Mac", "SentToT3", { arrivedIn: this.#front });
        this.#comes.push(`${this.#front} scrolls ${did.Scroll.pixels < 0 ? "down" : "up"}`);
      } else if (did.Lights) this.#lights = did.Lights.all.map(lightOf);
      else if (did.Save) {
        for (const button of did.Save.buttons) {
          const name = saved[button.key]!, shortcut = button.shortcut ? nameOf(button.shortcut) : nothing;
          if (this.#shortcuts[name] !== shortcut) { this.#fact("Key", name, "Saved", { shortcut }); this.#comes.push(`${name} is now ${shortcut}`); }
          this.#shortcuts[name] = shortcut;
        }
      } else throw new Error(`Nobody knows what ${JSON.stringify(did)} is`);
    }
    return seen;
  }
}
