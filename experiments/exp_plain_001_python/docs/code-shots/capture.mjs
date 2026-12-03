// Screenshot the source lines that loess-walkthrough.ipynb shows, from JupyterLab's editor.
// 1. in the experiment folder: micromamba run -n r-loess-linear jupyter lab --no-browser \
//      --port 18932 --IdentityProvider.token=loess
// 2. from the same folder: ego-browser nodejs < docs/code-shots/capture.mjs
// Run it again whenever a line number in a show_code call or in the two source files changes.
const EXPERIMENT = process.cwd();
const LAB = "http://127.0.0.1:18932/lab/tree";
const TOKEN = "loess";
const WIDTH = 1400;

const fs = await import("node:fs/promises");

// The line ranges come from the notebook, so the two never disagree.
const notebookPath = `${EXPERIMENT}/docs/loess-walkthrough.ipynb`;
let notebook;
try {
  notebook = JSON.parse(await fs.readFile(notebookPath, "utf8"));
} catch (error) {
  throw new Error(`cannot read the notebook at ${notebookPath}: ${error.message}`);
}
const ranges = { original_1d: new Set(), loess_se_1d: new Set() };
const argument = String.raw`(\[[^\]]*\]|"[^"]*")`;
for (const cell of notebook.cells.filter((item) => item.cell_type === "code")) {
  const calls = cell.source.join("").matchAll(new RegExp(`^show_code\\(${argument},\\s*${argument},`, "gm"));
  for (const [, left, right] of calls)
    for (const [name, text] of [["original_1d", left], ["loess_se_1d", right]])
      for (const [, first, last] of text.matchAll(/\((\d+),\s*(\d+)\)/g)) ranges[name].add(`${first}-${last}`);
}

const task = await taskSpace("capture loess walkthrough source lines");
const page = task.page("p1");
await page.cdp("Emulation.setDeviceMetricsOverride",
  { width: WIDTH, height: 2400, deviceScaleFactor: 2, mobile: false });

const open = async (name) => {
  await page.goto(`${LAB}/src/${name}.py?token=${TOKEN}&reset`, { timeout: 60_000 });
  await page.waitForSelector(".jp-FileEditor .cm-content", { state: "visible", timeout: 60_000 });
  await page.waitForTimeout(3000);
  await page.evaluate(() => {
    document.activeElement?.blur(); // no caret or active-line tint
    const style = document.createElement("style"); // black text; the notebook's tint is the only colour
    style.textContent = ".jp-FileEditor .cm-content * { color: #000 !important; }";
    document.head.append(style);
  });
};

const measure = (list) => {
  const editor = [...document.querySelectorAll(".jp-FileEditor")]
    .find((item) => item.getBoundingClientRect().width > 0);
  const lines = [...editor.querySelectorAll(".cm-content .cm-line")];
  const textRight = (line) => {
    const range = document.createRange();
    range.selectNodeContents(line);
    return range.getBoundingClientRect().right;
  };
  return {
    viewport: innerWidth,
    left: editor.querySelector(".cm-gutters").getBoundingClientRect().left,
    rects: list.map((key) => {
      const [first, last] = key.split("-").map(Number);
      const block = lines.slice(first - 1, last);
      return { key, top: block[0].getBoundingClientRect().top,
               bottom: block.at(-1).getBoundingClientRect().bottom,
               right: Math.max(...block.map(textRight)) };
    }),
  };
};

// First pass: the widest line over both files sets one width, so every shot has the same scale.
let right = 0;
for (const name of Object.keys(ranges)) {
  await open(name);
  const { rects } = await page.evaluate(measure, [...ranges[name]]);
  right = Math.max(right, ...rects.map((rect) => rect.right));
}

let count = 0;
for (const name of Object.keys(ranges)) {
  await open(name);
  const { viewport, left, rects } = await page.evaluate(measure, [...ranges[name]]);
  const scale = WIDTH / viewport; // the browser's zoom scales page coordinates
  for (const rect of rects) {
    const shot = await page.cdp("Page.captureScreenshot", { format: "png", clip: {
      x: left * scale, y: rect.top * scale, width: (right + 10 - left) * scale,
      height: (rect.bottom - rect.top) * scale, scale: 1 } });
    await fs.writeFile(`${EXPERIMENT}/docs/code-shots/${name}-${rect.key}.png`,
                       Buffer.from(shot.data, "base64"));
    count += 1;
  }
}
console.log(`wrote ${count} screenshots`);
await task.finish({ keep: [] });
