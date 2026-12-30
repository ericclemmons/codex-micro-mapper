// The Codex Micro on a Mac with T3 Code: the words. What can happen, as somebody at the desk can see it, and what it tells us.
import * as Domain from "@alchemy.run/domain";
import * as Schema from "effect/Schema";

const Name = Schema.String;
/** What a thread is doing. "finished" means: and you haven't looked yet. */
export const Doing = Schema.Literals(["needs you", "failed", "finished", "is working", "is idle"]);
export const App = Schema.Literals(["T3 Code", "another app"]);
/** A key without a shortcut, or an agent key without a thread. */
export const nothing = "nothing";
/** The shortcut a key has out of the box. */
export const itsOwn = "its own";
/** The Micro isn't there, so its lights aren't either. */
export const dark = "dark";

// ── What can happen ─────────────────────────────────────────────────────────

// To one of the six keys that can have a shortcut:
export class Pressed extends Domain.Event("Pressed", {}) {}
export class LetGo extends Domain.Event("LetGo", {}) {}
/** The Mac sees its shortcut go down, and come up again. */
export class WentDown extends Domain.Event("WentDown", {}) {}
export class CameUp extends Domain.Event("CameUp", {}) {}
/** Somebody recorded a shortcut for this key, and then pressed this very key. */
export class Confirmed extends Domain.Event("Confirmed", { shortcut: Name }) {}
/** From now on it does this. Also after a restart. */
export class Saved extends Domain.Event("Saved", { shortcut: Name }) {}

// To the Mac:
export class CameForward extends Domain.Event("CameForward", { app: App }) {}
/** A tap, or a scroll, that only T3 Code should get. */
export class SentToT3 extends Domain.Event("SentToT3", { arrivedIn: App }) {}
/** Somebody wants to record a shortcut for a key, and is done with it. */
export class RecordingBegan extends Domain.Event("RecordingBegan", { key: Name }) {}
export class RecordingEnded extends Domain.Event("RecordingEnded", {}) {}
/** What you type goes to the Mapper, and to nobody else. */
export class KeyboardTaken extends Domain.Event("KeyboardTaken", {}) {}
export class KeyboardGivenBack extends Domain.Event("KeyboardGivenBack", {}) {}

// To one of the six agent keys:
export class Shows extends Domain.Event("Shows", { thread: Name, doing: Doing, light: Name }) {}
export class Opened extends Domain.Event("Opened", { thread: Name }) {}

// ── What it tells us ────────────────────────────────────────────────────────

export const KeyState = Schema.Struct({ finger: Schema.Boolean, holds: Schema.Int, shortcut: Name, confirmed: Name, unasked: Schema.Int });
type KeyState = typeof KeyState.Type;
export const freshKey: KeyState = { finger: false, holds: 0, shortcut: itsOwn, confirmed: nothing, unasked: 0 };
export const keyAfter = {
  Pressed: (key: KeyState) => ({ ...key, finger: true }),
  LetGo: (key: KeyState) => ({ ...key, finger: false }),
  WentDown: (key: KeyState) => ({ ...key, holds: key.holds + 1 }),
  CameUp: (key: KeyState) => ({ ...key, holds: key.holds - 1 }),
  Confirmed: (key: KeyState, { shortcut }: Confirmed) => ({ ...key, confirmed: shortcut }),
  Saved: (key: KeyState, { shortcut }: Saved) => ({ ...key, shortcut, unasked: shortcut === nothing || shortcut === key.confirmed ? key.unasked : key.unasked + 1 }),
};

export const MacState = Schema.Struct({ front: App, recordingFor: Name, taken: Schema.Boolean, astray: Schema.Int, sent: Schema.Int });
type MacState = typeof MacState.Type;
export const freshMac: MacState = { front: "another app", recordingFor: nothing, taken: false, astray: 0, sent: 0 };
export const macAfter = {
  CameForward: (mac: MacState, { app }: CameForward) => ({ ...mac, front: app }),
  SentToT3: (mac: MacState, { arrivedIn }: SentToT3) => ({ ...mac, sent: mac.sent + 1, astray: arrivedIn === "T3 Code" ? mac.astray : mac.astray + 1 }),
  RecordingBegan: (mac: MacState, { key }: RecordingBegan) => ({ ...mac, recordingFor: key }),
  RecordingEnded: (mac: MacState) => ({ ...mac, recordingFor: nothing }),
  KeyboardTaken: (mac: MacState) => ({ ...mac, taken: true }),
  KeyboardGivenBack: (mac: MacState) => ({ ...mac, taken: false }),
};

export const AgentKeyState = Schema.Struct({ thread: Name, doing: Doing, light: Name, opened: Schema.Int, openedAnother: Schema.Int });
type AgentKeyState = typeof AgentKeyState.Type;
export const freshAgentKey: AgentKeyState = { thread: nothing, doing: "is idle", light: dark, opened: 0, openedAnother: 0 };
export const agentKeyAfter = {
  Shows: (key: AgentKeyState, { thread, doing, light }: Shows) => ({ ...key, thread, doing, light }),
  Opened: (key: AgentKeyState, { thread }: Opened) => ({ ...key, opened: key.opened + 1, openedAnother: thread === key.thread ? key.openedAnother : key.openedAnother + 1 }),
};

// ── What the rules call it ──────────────────────────────────────────────────

/** When this is so, that must be so too. */
export const when = (this_: boolean, that: boolean) => !this_ || that;
export const lightFor = (key: { readonly thread: string; readonly doing: typeof Doing.Type }) => (key.thread === nothing ? "off" :
  key.doing === "needs you" ? "orange, breathing" : key.doing === "failed" ? "red" : key.doing === "finished" ? "green" : key.doing === "is working" ? "blue, breathing" : "dim white");

export type Key = { readonly id: string } & KeyState;
export type Mac = { readonly id: string } & MacState;
export type AgentKey = { readonly id: string } & AgentKeyState;
export type Together = { readonly one: AgentKey; readonly other: AgentKey };
export type Everything = { readonly keys: ReadonlyArray<Key>; readonly macs: ReadonlyArray<Mac>; readonly agentKeys: ReadonlyArray<AgentKey> };
export type RulesAbout<Thing> = Readonly<Record<string, (thing: Thing) => boolean>>;
