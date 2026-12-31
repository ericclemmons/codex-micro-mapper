// The Codex Micro on a Mac with T3 Code: the scenes. People own this folder.
// Each one is played on the app's own code. On the left what somebody does, on the right what they see happen.
// T3 Code is in front at the start, unless a scene says otherwise, and opening a thread in it brings it forward.
type Doing = "needs you" | "failed" | "finished" | "is working" | "is idle";
type Thread = Doing | `pinned, ${Doing}`;
type Key = "Browser" | "Terminal" | "Settle" | "New" | "Mic" | "Codex";
/** Agent keys that can have a shortcut too. */
type Chat = `agent key ${3 | 4 | 5 | 6}`;
type App = "T3 Code" | "another app";

type Does =
  | `press ${Key}` | `let go of ${Key}` | `press agent key ${1 | 2 | 3 | 4 | 5 | 6}`
  | "turn the dial right" | "turn the dial left" | "press the dial"
  | "twist the dial right"            // five ticks at once
  | `push the stick ${"up" | "down" | "left" | "right"}` | "roll the stick around" | "let go of the stick"
  | `click ${Key | Chat} in the window` | "click Clear" | "close the window"
  | `type ${string}`                  // on the Mac's own keyboard
  | `${App} comes forward`
  | "unplug the Micro" | "plug the Micro in"
  | `${string}: ${Thread}`            // that thread, from now on
  | `${string} is settled`;           // it leaves the list
type Comes =
  | "nothing"
  | `${string} opens` | "T3 Code comes forward"
  | `T3 Code gets ${string}` | `T3 Code scrolls ${"up" | "down"}`
  | `${string} goes down` | `${string} comes up`
  | `${Key | Chat} is now ${string}`;
/** Everything that comes of it, in order. */
type Story = ReadonlyArray<readonly [Does, ...Comes[]]>;
type Scene = {
  /** The one you looked at last comes first, and is the one that is open. T3 Code lists them in this order too. Pinned ones are in the sidebar's order. */
  readonly threads?: Readonly<Record<string, Thread>>;
  /** What the six agent keys show at the end, left to right and top to bottom. */
  readonly keys?: ReadonlyArray<string>;
  readonly story: Story;
};

export const scenes: Readonly<Record<string, Scene>> = {
  // ── Agent keys ──
  "The top two keys open what is working, the lower four are ⌘1 to ⌘4": {
    threads: { Ada: "is idle", Busy: "is working", Slow: "is working", Done: "finished", Ask: "needs you" },
    story: [["press agent key 1", "Busy opens"], ["press agent key 2", "Slow opens"], ["press agent key 3", "T3 Code gets ⌘1"], ["press agent key 4", "T3 Code gets ⌘2"], ["press agent key 5", "T3 Code gets ⌘3"], ["press agent key 6", "T3 Code gets ⌘4"]],
    keys: ["Busy", "Slow", "Ada", "Done", "Ask", "nothing"],
  },
  "The lower four keys show the first four sidebar threads": {
    threads: { Ada: "is idle", Pin1: "pinned, is idle", Bob: "is idle", Pin2: "pinned, is idle", Pin3: "pinned, needs you", Cid: "is idle", Dan: "is idle", Eve: "failed" },
    story: [["press agent key 1", "nothing"], ["press agent key 2", "nothing"]],
    keys: ["nothing", "nothing", "Pin1", "Pin2", "Pin3", "Ada"],
  },
  "Looking at a thread doesn't move it": {
    threads: { Ada: "is idle", Bob: "is idle", Cid: "is idle", Dan: "is idle" },
    story: [["press agent key 6", "T3 Code gets ⌘4"], ["press agent key 5", "T3 Code gets ⌘3"]],
    keys: ["nothing", "nothing", "Ada", "Bob", "Cid", "Dan"],
  },
  "A thread leaves the lower keys while it works, and comes back first": {
    threads: { Ada: "is idle", Bob: "is idle", Cid: "is idle" },
    story: [["Cid: is working"], ["press agent key 1", "Cid opens"], ["Cid: finished"]],
    keys: ["nothing", "nothing", "Cid", "Ada", "Bob", "nothing"],
  },
  "The keys move with the sidebar order": {
    threads: { Ada: "is idle", Bob: "is idle", Cid: "is idle", Dan: "is idle", Eve: "is idle" },
    story: [["Bob is settled"], ["press agent key 4", "T3 Code gets ⌘2"]],
    keys: ["nothing", "nothing", "Ada", "Cid", "Dan", "Eve"],
  },
  "From another app, one press of a lower key is enough": {
    threads: { Ada: "is idle", Bob: "is idle" },
    story: [["another app comes forward"], ["press agent key 4", "T3 Code comes forward", "T3 Code gets ⌘2"]],
  },
  "A lower key doesn't end up as the shortcut you record": {
    threads: { Ada: "is idle" },
    story: [["click Terminal in the window"], ["press agent key 3", "nothing"], ["close the window"], ["press agent key 3", "T3 Code gets ⌘1"]],
  },

  "A lower key can have another shortcut, for any app, and then shows no thread": {
    threads: { Ada: "is idle", Bob: "finished" },
    story: [["click agent key 3 in the window", "nothing"], ["type ⌃A", "nothing"], ["press agent key 3", "agent key 3 is now ⌃A"], ["another app comes forward"], ["press agent key 3", "⌃A goes down", "⌃A comes up"]],
    keys: ["nothing", "nothing", "nothing", "Bob", "nothing", "nothing"],
  },
  "With its own shortcut back, it is a sidebar chat again": {
    threads: { Ada: "is idle", Bob: "is idle" },
    story: [["click agent key 3 in the window"], ["click Clear", "agent key 3 is now nothing"], ["press agent key 3", "nothing"], ["click agent key 3 in the window"], ["type ⌘1"], ["press agent key 3", "agent key 3 is now ⌘1"], ["another app comes forward"], ["press agent key 3", "T3 Code comes forward", "T3 Code gets ⌘1"]],
    keys: ["nothing", "nothing", "Ada", "Bob", "nothing", "nothing"],
  },

  // ── The dial ──
  "The dial visits everything that waits, most urgent first, and then goes around": {
    threads: { Home: "is idle", Busy: "is working", Done: "finished", Ask: "needs you" },
    story: [["turn the dial right", "Ask opens"], ["turn the dial right", "Done opens"], ["turn the dial right", "Busy opens"], ["turn the dial right", "Ask opens"], ["turn the dial right", "Busy opens"]],
  },
  "A failure comes before what is finished": {
    threads: { Home: "is idle", Done: "finished", Oops: "failed" },
    story: [["turn the dial right", "Oops opens"], ["turn the dial right", "Done opens"]],
  },
  "Who needs you is found even without a key of their own": {
    threads: { A: "is idle", B: "is idle", C: "is idle", D: "is idle", Far: "needs you", Old: "finished" },
    story: [["turn the dial right", "Far opens"]],
  },
  "A thread that has something new comes first again": {
    threads: { Home: "is idle", Ask: "needs you", Busy: "is working", Slow: "is working" },
    story: [["turn the dial right", "Ask opens"], ["turn the dial right", "Busy opens"], ["turn the dial right", "Slow opens"], ["Busy: needs you"], ["turn the dial right", "Busy opens"], ["turn the dial right", "Ask opens"]],
  },
  "The dial leaves the thread you are in, even if it needs you": {
    threads: { Ask: "needs you", Busy: "is working" },
    story: [["turn the dial right", "Busy opens"], ["turn the dial right", "Ask opens"]],
  },
  "Nobody waits: the dial just brings T3 Code forward": {
    threads: { Home: "is idle", Bob: "is idle" },
    story: [["another app comes forward"], ["turn the dial right", "T3 Code comes forward"]],
  },
  "The dial goes back the way you came, and forward again": {
    threads: { Home: "is idle", Busy: "is working", Ask: "needs you" },
    story: [["turn the dial right", "Ask opens"], ["turn the dial right", "Busy opens"], ["turn the dial left", "Ask opens"], ["turn the dial left", "Home opens"], ["turn the dial left", "nothing"], ["turn the dial right", "Ask opens"]],
  },
  "The dial also goes back over what an agent key opened": {
    threads: { Home: "is idle", Bob: "is idle", Cid: "is idle" },
    story: [["press agent key 4", "T3 Code gets ⌘2"], ["press agent key 5", "T3 Code gets ⌘3"], ["turn the dial left", "Bob opens"], ["turn the dial left", "Home opens"]],
  },
  "The dial steps over a thread that is gone": {
    threads: { Home: "is idle", Bob: "is idle", Cid: "is idle" },
    story: [["press agent key 4", "T3 Code gets ⌘2"], ["press agent key 5", "T3 Code gets ⌘3"], ["Bob is settled"], ["turn the dial left", "Home opens"]],
  },
  "One twist is one thread": {
    threads: { Home: "is idle", Busy: "is working", Ask: "needs you" },
    story: [["twist the dial right", "Ask opens"]],
  },

  // ── Another app is in front ──
  "In T3 Code the keys type its shortcuts": {
    story: [["press Browser", "T3 Code gets ⇧⌘J"], ["press Terminal", "T3 Code gets ⌘J"], ["press Settle", "T3 Code gets ⇧⌘S"], ["press New", "T3 Code gets ⌘N"], ["press the dial", "T3 Code gets ⌘K"]],
  },
  "In another app they only bring T3 Code forward, and the next press types": {
    story: [["another app comes forward"], ["press Settle", "T3 Code comes forward"], ["let go of Settle", "nothing"], ["press Settle", "T3 Code gets ⇧⌘S"]],
  },
  "A push of the stick brings T3 Code forward once, and then scrolls it": {
    story: [["another app comes forward"], ["push the stick down", "T3 Code comes forward"], ["push the stick down", "T3 Code scrolls down"], ["let go of the stick", "nothing"]],
  },
  "Another app that comes forward isn't scrolled": {
    story: [["push the stick up", "T3 Code scrolls up"], ["another app comes forward", "nothing"], ["push the stick up", "nothing"], ["let go of the stick"], ["push the stick up", "T3 Code comes forward"]],
  },

  // ── The stick ──
  "Left and right go back and forward, once per push": {
    story: [["push the stick left", "T3 Code gets ⌘["], ["push the stick left", "nothing"], ["let go of the stick", "nothing"], ["push the stick right", "T3 Code gets ⌘]"]],
  },
  "A sloppy scroll doesn't leave the thread": {
    story: [["push the stick down", "T3 Code scrolls down"], ["push the stick right", "nothing"], ["let go of the stick", "nothing"]],
  },

  // ── The microphone key ──
  "The microphone key holds Option as long as you hold it, in any app": {
    story: [["another app comes forward"], ["press Mic", "⌥ goes down"], ["let go of Mic", "⌥ comes up"]],
  },
  "Unplugging the Micro lets go of Option": {
    story: [["press Mic", "⌥ goes down"], ["unplug the Micro", "⌥ comes up"], ["plug the Micro in", "nothing"]],
  },
  "Letting go counts, also in the middle of recording": {
    story: [["press Mic", "⌥ goes down"], ["click Terminal in the window", "nothing"], ["let go of Mic", "⌥ comes up"]],
  },

  // ── The Codex key ──
  "The Codex key is Return, in any app": {
    threads: { Home: "is idle", Ask: "needs you" },
    story: [["press Codex", "Return goes down"], ["let go of Codex", "Return comes up"], ["another app comes forward"], ["press Codex", "Return goes down"], ["let go of Codex", "Return comes up"]],
  },

  // ── A new shortcut for a key ──
  "A new shortcut counts once you press the key it is for": {
    story: [["click Terminal in the window", "nothing"], ["type ⌃A", "nothing"], ["press Terminal", "Terminal is now ⌃A"], ["let go of Terminal", "nothing"], ["press Terminal", "⌃A goes down"], ["let go of Terminal", "⌃A comes up"]],
  },
  "Another key doesn't confirm it, and does nothing meanwhile": {
    story: [["click Terminal in the window"], ["type ⌃A"], ["press Settle", "nothing"], ["let go of Settle", "nothing"], ["press Terminal", "Terminal is now ⌃A"]],
  },
  "Closing the window before that changes nothing": {
    story: [["click Terminal in the window"], ["type ⌃A"], ["close the window", "nothing"], ["press Terminal", "T3 Code gets ⌘J"]],
  },
  "Escape gives up": {
    story: [["click Terminal in the window"], ["type Escape", "nothing"], ["press Terminal", "T3 Code gets ⌘J"]],
  },
  "Clicking the key again gives up too": {
    story: [["click Terminal in the window"], ["click Terminal in the window", "nothing"], ["press Terminal", "T3 Code gets ⌘J"]],
  },
  "A cleared key does nothing": {
    story: [["click Terminal in the window"], ["click Clear", "Terminal is now nothing"], ["press Terminal", "nothing"]],
  },
  "The Codex key can have a shortcut, and without one it goes to the next thread": {
    threads: { Home: "is idle", Ask: "needs you" },
    story: [["click Codex in the window"], ["type ⌃A"], ["press Codex", "Codex is now ⌃A"], ["let go of Codex"], ["click Codex in the window"], ["click Clear", "Codex is now nothing"], ["press Codex", "Ask opens"]],
  },
};
