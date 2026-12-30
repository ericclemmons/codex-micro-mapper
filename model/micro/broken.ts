// Which of the people's rules do these facts break? `facts`: what somebody at the desk saw, one list per thing they did.
import * as Rules from "../../domain/micro/rules.ts";
import * as Words from "../../domain/micro/words.ts";
import type { Fact } from "./desk.ts";

const things: Record<Fact["aggregate"], { fresh: object; after: Record<string, any>; rules: Record<string, (thing: any) => boolean> }> = {
  Key: { fresh: Words.freshKey, after: Words.keyAfter, rules: Rules.key },
  Mac: { fresh: Words.freshMac, after: Words.macAfter, rules: Rules.mac },
  AgentKey: { fresh: Words.freshAgentKey, after: Words.agentKeyAfter, rules: Rules.agentKey },
};

export const look = (facts: ReadonlyArray<ReadonlyArray<Fact>>) => {
  const broken = new Set<string>(), happened = new Set<string>();
  const all: Record<Fact["aggregate"], Map<string, any>> = { Key: new Map(), Mac: new Map(), AgentKey: new Map() };
  for (const step of facts) {
    // The rules of each thing, after everything that happens to it.
    for (const { aggregate, id, event } of step) {
      const { fresh, after, rules } = things[aggregate], evolve = after[event._tag];
      if (!evolve) { broken.add(`There is no word for ${event._tag}`); continue; }
      const now = { ...evolve(all[aggregate].get(id) ?? { id, ...fresh }, event), id };
      all[aggregate].set(id, now);
      for (const [rule, holds] of Object.entries(rules)) if (!holds(now)) broken.add(rule);
    }
    // And once that is done: the rules about several, and what has happened by now.
    const agentKeys = [...all.AgentKey.values()], everything = { keys: [...all.Key.values()], macs: [...all.Mac.values()], agentKeys };
    for (const [rule, holds] of Object.entries(Rules.together)) if (agentKeys.some((one) => agentKeys.some((other) => one !== other && !holds({ one, other })))) broken.add(rule);
    for (const [name, holds] of Object.entries(Rules.canHappen)) if (holds(everything)) happened.add(name);
  }
  return { broken: [...broken], happened: [...happened] };
};
