// The simplest machine that keeps the rules. Agents own this file. prove.ts proves it, for every state and not just for examples.
// The app's own code does more (it says which thread comes next); orders.ts holds that code to the same rules.
import * as Domain from "@alchemy.run/domain";
import * as Schema from "effect/Schema";
import * as Rules from "../../domain/micro/rules.ts";
import * as Words from "../../domain/micro/words.ts";
import { CameForward, CameUp, Confirmed, dark, itsOwn, KeyboardGivenBack, KeyboardTaken, LetGo, lightFor, nothing, Opened, Pressed, RecordingBegan, RecordingEnded, Saved, SentToT3, Shows, WentDown } from "../../domain/micro/words.ts";

const Id = Schema.String;
/** Which key the shortcut that somebody typed is for. It waits for that key. */
export class Typed extends Domain.Event("Typed", { key: Id, shortcut: Id }) {}
export class Forgotten extends Domain.Event("Forgotten", {}) {}
export class PutOn extends Domain.Event("PutOn", { key: Id }) {}
export class CameOff extends Domain.Event("CameOff", {}) {}

export class PressKey extends Domain.Command("PressKey", { input: { mac: Id, key: Id }, events: [Pressed, Confirmed, Saved, Forgotten, WentDown, SentToT3, CameForward] }) {}
export class LetGoOfKey extends Domain.Command("LetGoOfKey", { input: { key: Id }, events: [CameUp, LetGo] }) {}
export class ClickKey extends Domain.Command("ClickKey", { input: { mac: Id, key: Id }, events: [RecordingBegan, KeyboardTaken, Forgotten] }) {}
export class TypeShortcut extends Domain.Command("TypeShortcut", { input: { mac: Id, shortcut: Id }, events: [KeyboardGivenBack, RecordingEnded, Typed] }) {}
export class CloseWindow extends Domain.Command("CloseWindow", { input: { mac: Id }, events: [KeyboardGivenBack, RecordingEnded, Forgotten] }) {}
export class SwitchTo extends Domain.Command("SwitchTo", { input: { mac: Id, app: Words.App }, events: [CameForward] }) {}
/** T3 Code's list has changed: a thread goes on that free agent key, or off it, or does something else. The light follows with LightUp. */
export class PutThread extends Domain.Command("PutThread", { input: { agentKey: Id, thread: Id, doing: Words.Doing }, events: [Shows, PutOn] }) {}
export class TakeOff extends Domain.Command("TakeOff", { input: { agentKey: Id, thread: Id }, events: [Shows, CameOff] }) {}
export class LightUp extends Domain.Command("LightUp", { input: { agentKey: Id, doing: Words.Doing }, events: [Shows] }) {}
export class PressAgentKey extends Domain.Command("PressAgentKey", { input: { agentKey: Id }, events: [Opened] }) {}

export class Key extends Domain.Aggregate("Key", {
  id: Id, state: Words.KeyState, initial: Words.freshKey, commands: [LetGoOfKey], keyOf: (command) => command.key, events: [Pressed, WentDown, Confirmed, Saved],
  decide: { LetGoOfKey: (key) => (!key.finger ? [] : key.holds > 0 ? [new CameUp(), new LetGo()] : [new LetGo()]) },
  evolve: Words.keyAfter, invariants: Rules.key as never,
}) {}

export class Mac extends Domain.Aggregate("Mac", {
  id: Id, state: Words.MacState, initial: Words.freshMac, commands: [SwitchTo], keyOf: (command) => command.mac,
  events: [SentToT3, RecordingBegan, RecordingEnded, KeyboardTaken, KeyboardGivenBack],
  decide: { SwitchTo: (_, { app }) => [new CameForward({ app })] }, evolve: Words.macAfter, invariants: Rules.mac as never,
}) {}

/** The shortcut that has been typed, and still has to be confirmed. */
export class Waiting extends Domain.Aggregate("Waiting", {
  id: Id, state: Schema.Struct({ key: Id, shortcut: Id }), initial: { key: nothing, shortcut: nothing }, events: [Typed, Forgotten],
  evolve: { Typed: (_, { key, shortcut }) => ({ key, shortcut }), Forgotten: () => ({ key: nothing, shortcut: nothing }) },
}) {}

export class AgentKey extends Domain.Aggregate("AgentKey", {
  id: Id, state: Words.AgentKeyState, initial: Words.freshAgentKey, commands: [LightUp, PressAgentKey], keyOf: (command) => command.agentKey, events: [Shows],
  decide: { LightUp: ({ thread }, { doing }) => [new Shows({ thread, doing, light: lightFor({ thread, doing }) })],
    PressAgentKey: (key) => (key.thread === nothing ? [] : [new Opened({ thread: key.thread })]) },
  evolve: Words.agentKeyAfter, invariants: Rules.agentKey as never,
}) {}

/** Which agent key a thread is on. */
export class Place extends Domain.Aggregate("Place", {
  id: Id, state: Schema.Struct({ isOnOne: Schema.Boolean, key: Id }), initial: { isOnOne: false, key: nothing }, events: [PutOn, CameOff],
  evolve: { PutOn: (_, { key }) => ({ isOnOne: true, key }), CameOff: (place) => ({ ...place, isOnOne: false }) },
}) {}

export class Pressing extends Domain.Decision(PressKey, {
  reads: { mac: Mac, key: Key, waiting: Waiting }, keyOf: ({ mac, key }) => ({ mac, key, waiting: mac }),
  decide: ({ mac, key, waiting }) => {
    if (key.state.finger) return [];
    const pressed = key.record(new Pressed()), { shortcut } = waiting.state;
    if (waiting.state.key === key.id) return [pressed, key.record(new Confirmed({ shortcut })), key.record(new Saved({ shortcut })), waiting.record(new Forgotten())];
    if (waiting.state.key !== nothing || mac.state.recordingFor !== nothing || key.state.shortcut === nothing) return [pressed];
    if (key.state.shortcut !== itsOwn) return [pressed, key.record(new WentDown())];
    return [pressed, mac.state.front === "T3 Code" ? mac.record(new SentToT3({ arrivedIn: "T3 Code" })) : mac.record(new CameForward({ app: "T3 Code" }))];
  },
}) {}

export class Clicking extends Domain.Decision(ClickKey, {
  reads: { mac: Mac, waiting: Waiting }, keyOf: ({ mac }) => ({ mac, waiting: mac }),
  decide: ({ mac, waiting }, { key }) => (key === nothing ? [] : [waiting.record(new Forgotten()), mac.record(new RecordingBegan({ key })), mac.record(new KeyboardTaken())]),
}) {}

export class Typing extends Domain.Decision(TypeShortcut, {
  reads: { mac: Mac, waiting: Waiting }, keyOf: ({ mac }) => ({ mac, waiting: mac }),
  decide: ({ mac, waiting }, { shortcut }) => (!mac.state.taken ? [] :
    [mac.record(new KeyboardGivenBack()), mac.record(new RecordingEnded()), waiting.record(new Typed({ key: mac.state.recordingFor, shortcut }))]),
}) {}

export class Closing extends Domain.Decision(CloseWindow, {
  reads: { mac: Mac, waiting: Waiting }, keyOf: ({ mac }) => ({ mac, waiting: mac }),
  decide: ({ mac, waiting }) => [mac.record(new KeyboardGivenBack()), mac.record(new RecordingEnded()), waiting.record(new Forgotten())],
}) {}

export class Putting extends Domain.Decision(PutThread, {
  reads: { key: AgentKey, place: Place }, keyOf: ({ agentKey, thread }) => ({ key: agentKey, place: thread }),
  // The key must be free, and the thread on no other key.
  decide: ({ key, place }, { thread, doing }) => (thread === nothing || key.state.thread !== nothing || place.state.isOnOne ? [] :
    [place.record(new PutOn({ key: key.id })), key.record(new Shows({ thread, doing, light: dark }))]),
}) {}

export class TakingOff extends Domain.Decision(TakeOff, {
  reads: { key: AgentKey, place: Place }, keyOf: ({ agentKey, thread }) => ({ key: agentKey, place: thread }),
  decide: ({ key, place }, { thread }) => (thread === nothing || key.state.thread !== thread ? [] :
    [place.record(new CameOff()), key.record(new Shows({ thread: nothing, doing: "is idle", light: dark }))]),
}) {}

/** The rules speak of a thing by its own name: `key.finger`, and `key.id`. */
const plain = <State extends object>({ id, state }: { readonly id: string; readonly state: State }) => ({ ...state, id });
type Instances<State> = ReadonlyArray<{ readonly id: string; readonly state: State }>;
const all = (desk: { readonly Key: Instances<typeof Words.KeyState.Type>; readonly Mac: Instances<typeof Words.MacState.Type>; readonly AgentKey: Instances<typeof Words.AgentKeyState.Type> }) =>
  ({ keys: desk.Key.map(plain), macs: desk.Mac.map(plain), agentKeys: desk.AgentKey.map(plain) });

export class Model extends Domain.Model("Model", {
  aggregates: [Key, Mac, Waiting, AgentKey, Place], decisions: [Pressing, Clicking, Typing, Closing, Putting, TakingOff],
  relations: {
    "No thread is on two keys in the same row": Domain.Relation({ over: { one: AgentKey, other: AgentKey }, holds: ({ one, other }) => Rules.together["No thread is on two keys in the same row"]({ one: plain(one), other: plain(other) }) }),
    "A thread knows its key": Domain.Relation({ over: { key: AgentKey, place: Place }, holds: ({ key, place }) => Words.when(key.state.thread !== nothing && key.state.thread === place.id, place.state.isOnOne && place.state.key === key.id) }),
  },
  sometimes: {
    "A key gets a new shortcut": (desk) => Rules.canHappen["A key gets a new shortcut"](all(desk as never)),
    "Something is held down": (desk) => Rules.canHappen["Something is held down"](all(desk as never)),
    "Something reaches T3 Code": (desk) => Rules.canHappen["Something reaches T3 Code"](all(desk as never)),
    "An agent key opens its thread": (desk) => Rules.canHappen["An agent key opens its thread"](all(desk as never)),
  },
}) {}
export class ModelApi extends Domain.Api("ModelApi", { model: Model, commands: ["PressKey", "LetGoOfKey", "ClickKey", "TypeShortcut", "CloseWindow", "SwitchTo", "PutThread", "TakeOff", "LightUp", "PressAgentKey"], views: [], streams: [], queries: [] }) {}
