// The Codex Micro on a Mac with T3 Code: the rules. People own this folder. Agents own the code, and may do there
// what they like as long as it keeps to this. To change what the Mapper does, change it here first.
//
//   a key         one of the six in the bottom two rows. It has a shortcut, and you can give it another one
//   an agent key  one of the six above them. It shows a T3 Code thread, and opens it. The lower four are keys as well:
//                 their shortcuts are ⌘1 to ⌘4, and with another one they show no thread
//   recording     somebody clicked a key in the window, and the next shortcut they type is meant for it
//
// scenes.ts says which thread comes next. Not in here: the bytes the Micro sends, T3 Code's database, how the window looks.
import { dark, itsOwn, lightFor, nothing, when, type AgentKey, type Everything, type Key, type Mac, type RulesAbout, type Together } from "./words.ts";

// ── At every moment ─────────────────────────────────────────────────────────

export const key = {
  "Nothing is held down that no finger holds": (key) => when(key.holds > 0, key.finger),
  "Nothing goes down twice before it comes up": (key) => key.holds === 0 || key.holds === 1,
  "A key gets no shortcut that wasn't confirmed on that key": (key) => key.unasked === 0,
} satisfies RulesAbout<Key>;

export const mac = {
  "What is meant for T3 Code never lands in another app": (mac) => mac.astray === 0,
  "Your keyboard is yours, except while you record a shortcut": (mac) => when(mac.taken, mac.recordingFor !== nothing),
} satisfies RulesAbout<Mac>;

export const agentKey = {
  "Its light says what its thread is doing": (key) => when(key.light !== dark, key.light === lightFor(key)),
  "It opens the thread it shows": (key) => key.openedAnother === 0,
} satisfies RulesAbout<AgentKey>;

export const together = {
  "No thread is on two keys in the same row": ({ one, other }) => when(one.thread !== nothing && sameRow(one, other), one.thread !== other.thread),
} satisfies RulesAbout<Together>;

const isOnTop = (key: AgentKey) => key.id === "1" || key.id === "2";
const sameRow = (one: AgentKey, other: AgentKey) => isOnTop(one) === isOnTop(other);

// ── What must be able to happen: code that does nothing keeps all the rules above ──

export const canHappen = {
  "A key gets a new shortcut": ({ keys }) => keys.some((key) => key.shortcut !== itsOwn && key.shortcut !== nothing),
  "Something is held down": ({ keys }) => keys.some((key) => key.holds > 0),
  "Something reaches T3 Code": ({ macs }) => macs.some((mac) => mac.sent > 0),
  "An agent key opens its thread": ({ agentKeys }) => agentKeys.some((key) => key.opened > 0),
} satisfies RulesAbout<Everything>;
