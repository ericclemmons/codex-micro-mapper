// node model/micro/scenes.ts   every scene of domain/micro/scenes.ts, on the app's own code. PRINT=1 shows each step.
import { scenes } from "../../domain/micro/scenes.ts";
import { look } from "./broken.ts";
import { App, Desk } from "./desk.ts";

const app = new App(), started = Date.now();
let bad = 0;
for (const [name, scene] of Object.entries(scenes)) {
  const said: string[] = [], desk = new Desk(app);
  try {
    await desk.start(scene.threads);
    for (const [does, ...expected] of scene.story) {
      const comes = await desk.does(does), want = expected.filter((one) => one !== "nothing");
      if (process.env.PRINT) console.log(`      ${does.padEnd(36)} ${comes.join(", ") || "nothing"}`);
      if (expected.length && comes.join() !== want.join()) said.push(`${does}: ${comes.join(", ") || "nothing"}, and not ${want.join(", ") || "nothing"}`);
    }
    if (scene.keys && desk.keys.join() !== scene.keys.join()) said.push(`the agent keys show ${desk.keys.join(", ")}`);
    said.push(...look(desk.facts).broken);
  } catch (error) { said.push(String(error)); }
  if (said.length) bad++;
  console.log(`${said.length ? "✗" : "✓"} ${name}`);
  for (const line of said) console.log(`      ${line}`);
}
app.close();
console.log(`${Object.keys(scenes).length - bad} of ${Object.keys(scenes).length} scenes, ${((Date.now() - started) / 1000).toFixed(1)} s`);
process.exitCode = bad ? 1 : 0;
