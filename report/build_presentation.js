const fs = require("node:fs");
const path = require("node:path");
const PptxGenJS = require("pptxgenjs");
const JSZip = require("jszip");

const ROOT = path.resolve(__dirname, "..");
const OUTPUT = path.join(__dirname, "household_power_kmeans_presentation.pptx");
const FONT_HEAD = "Cambria";
const FONT_BODY = "Calibri";
const THEME = {
  name: "Household Power",
  headFontFace: FONT_HEAD,
  bodyFontFace: FONT_BODY,
  colors: {
    dk1: "102A36",
    lt1: "FFFFFF",
    dk2: "31515B",
    lt2: "EAF3F2",
    accent1: "0B8F87",
    accent2: "F2B84B",
    accent3: "EF725F",
    accent4: "477B9E",
    accent5: "94B77E",
    accent6: "7B8A91",
    hlink: "0B8F87",
    folHlink: "6B5B95",
  },
};

const pptx = new PptxGenJS();
pptx.layout = "LAYOUT_WIDE";
pptx.author = "Issam Mekni and Nidhal Saddouri";
pptx.subject = "Classical and MapReduce K-Means comparison";
pptx.title = "Household Electricity, Clustered";
pptx.company = "ISLAIB";
pptx.lang = "en-US";
pptx.theme = {
  headFontFace: FONT_HEAD,
  bodyFontFace: FONT_BODY,
  lang: "en-US",
};

const C = pptx.SchemeColor;
let objectId = 0;

function nextName(prefix) {
  objectId += 1;
  return `${prefix} ${objectId}`;
}

pptx.defineSlideMaster({
  title: "CONTENT",
  background: { color: THEME.colors.lt1 },
  objects: [
    {
      placeholder: {
        options: {
          name: "title",
          type: "title",
          x: 0.68,
          y: 0.34,
          w: 12.0,
          h: 0.68,
          fontFace: FONT_HEAD,
          fontSize: 36,
          bold: true,
          color: C.text1,
          margin: 0,
          objectName: "Content slide title",
        },
      },
    },
    {
      text: {
        text: "UCI HOUSEHOLD POWER / K-MEANS STUDY",
        options: {
          x: 0.68,
          y: 7.12,
          w: 8.5,
          h: 0.18,
          fontFace: FONT_BODY,
          fontSize: 9,
          color: C.text2,
          margin: 0,
          isTextBox: true,
          objectName: "Content slide footer",
        },
      },
    },
  ],
  slideNumber: {
    x: 12.12,
    y: 7.07,
    w: 0.5,
    h: 0.22,
    fontFace: FONT_BODY,
    fontSize: 10,
    color: C.accent1,
    align: "right",
    margin: 0,
  },
});

pptx.defineSlideMaster({
  title: "DARK",
  background: { color: THEME.colors.dk1 },
  objects: [
    {
      placeholder: {
        options: {
          name: "title",
          type: "title",
          x: 0.82,
          y: 0.82,
          w: 10.7,
          h: 1.6,
          fontFace: FONT_HEAD,
          fontSize: 42,
          bold: true,
          color: C.background1,
          margin: 0,
          objectName: "Dark slide title",
        },
      },
    },
    {
      text: {
        text: "ISLAIB  /  2026-2027",
        options: {
          x: 0.82,
          y: 7.06,
          w: 6.0,
          h: 0.2,
          fontFace: FONT_BODY,
          fontSize: 10,
          color: C.background2,
          margin: 0,
          isTextBox: true,
          objectName: "Dark slide footer",
        },
      },
    },
  ],
  slideNumber: {
    x: 12.12,
    y: 7.06,
    w: 0.5,
    h: 0.22,
    fontFace: FONT_BODY,
    fontSize: 10,
    color: C.accent2,
    align: "right",
    margin: 0,
  },
});

function addText(slide, text, options) {
  slide.addText(text, {
    isTextBox: true,
    margin: 0,
    fontFace: FONT_BODY,
    color: C.text1,
    ...options,
    objectName: options.objectName || nextName("Text"),
  });
}

function addCard(slide, x, y, w, h, fill = C.background2, name = "Card") {
  slide.addShape(pptx.ShapeType.roundRect, {
    x,
    y,
    w,
    h,
    rectRadius: 0.12,
    fill: { color: fill },
    line: { color: fill, transparency: 100 },
    objectName: nextName(name),
  });
}

function addDot(slide, x, y, diameter, color, transparency = 0) {
  slide.addShape(pptx.ShapeType.ellipse, {
    x,
    y,
    w: diameter,
    h: diameter,
    fill: { color, transparency },
    line: { color, transparency: 100 },
    objectName: nextName("Energy motif dot"),
  });
}

function addTitle(slide, title) {
  slide.addText(title, { placeholder: "title" });
}

function addContainImage(slide, imagePath, x, y, w, h, name) {
  const image = fs.readFileSync(imagePath);
  const imageWidth = image.readUInt32BE(16);
  const imageHeight = image.readUInt32BE(20);
  const scale = Math.min(w / imageWidth, h / imageHeight);
  const renderedWidth = imageWidth * scale;
  const renderedHeight = imageHeight * scale;
  slide.addImage({
    path: imagePath,
    x: x + (w - renderedWidth) / 2,
    y: y + (h - renderedHeight) / 2,
    w: renderedWidth,
    h: renderedHeight,
    objectName: name,
  });
}

function addSection(title) {
  pptx.addSection({ title });
}

function addSlide(masterName, sectionTitle, title) {
  const slide = pptx.addSlide({ masterName, sectionTitle });
  if (title) addTitle(slide, title);
  return slide;
}

function readCsv(filePath) {
  const rows = fs.readFileSync(filePath, "utf8").trim().split(/\r?\n/);
  const parseRow = (line) => {
    const fields = [];
    let field = "";
    let quoted = false;
    for (let index = 0; index < line.length; index += 1) {
      const character = line[index];
      if (character === '"' && line[index + 1] === '"' && quoted) {
        field += '"';
        index += 1;
      } else if (character === '"') {
        quoted = !quoted;
      } else if (character === "," && !quoted) {
        fields.push(field);
        field = "";
      } else {
        field += character;
      }
    }
    fields.push(field);
    return fields;
  };
  const headers = parseRow(rows[0]);
  return rows.slice(1).map((line) => {
    const values = parseRow(line);
    return Object.fromEntries(headers.map((header, index) => [header, values[index]]));
  });
}

function addNotes(slide, text) {
  slide.addNotes(text);
}

const resultsDir = path.join(ROOT, "results/household_power");
const fullRunDir = path.join(resultsDir, "rows_2049280");
const comparison = readCsv(path.join(resultsDir, "comparison.csv"));
const classical = comparison.find((row) => row.method === "classical" && row.status === "success");
const mapreduce = comparison.find((row) => row.method === "mapreduce" && row.status === "success");
if (!classical || !mapreduce || Number(classical.rows) !== 2049280 || Number(mapreduce.rows) !== 2049280) {
  throw new Error("Expected successful classical and MapReduce results for all 2,049,280 cleaned rows.");
}

const membership = readCsv(path.join(fullRunDir, "classical_cluster_sizes.csv"));
const centroids = readCsv(path.join(fullRunDir, "classical_centroids.csv"));
const classicSeconds = Number(classical.elapsed_seconds);
const mapreduceSeconds = Number(mapreduce.elapsed_seconds);
const runtimeRatio = mapreduceSeconds / classicSeconds;
const totalRows = Number(classical.rows);
const clusterRows = membership.map((row) => ({
  cluster: Number(row.cluster),
  observations: Number(row.observations),
}));
const clusterShare = (observations) => `${(100 * observations / totalRows).toFixed(1)}%`;

addSection("Overview");
{
  const slide = addSlide("DARK", "Overview", "Household electricity,\nclustered");
  addText(
    slide,
    "Classical K-Means vs MapReduce K-Means\non the complete cleaned dataset",
    {
      x: 0.86,
      y: 2.55,
      w: 7.1,
      h: 0.75,
      fontFace: FONT_BODY,
      fontSize: 21,
      color: C.background2,
      breakLine: false,
      objectName: "Cover subtitle",
    }
  );
  addText(slide, "One result. Two execution strategies.", {
    x: 0.86,
    y: 3.55,
    w: 6.8,
    h: 0.42,
    fontFace: FONT_BODY,
    fontSize: 17,
    italic: true,
    color: C.accent2,
    objectName: "Cover thesis",
  });
  addDot(slide, 9.2, 1.1, 2.6, C.accent1, 8);
  addDot(slide, 9.63, 1.53, 1.75, C.accent2, 8);
  addDot(slide, 10.0, 1.9, 1.0, C.accent3, 0);
  addText(slide, "2.05M", {
    x: 8.5,
    y: 4.35,
    w: 2.5,
    h: 0.7,
    fontFace: FONT_HEAD,
    fontSize: 36,
    bold: true,
    color: C.background1,
    align: "center",
    objectName: "Cover cleaned rows metric",
  });
  addText(slide, "cleaned observations", {
    x: 8.3,
    y: 5.06,
    w: 2.9,
    h: 0.3,
    fontSize: 14,
    color: C.background2,
    align: "center",
    objectName: "Cover cleaned rows label",
  });
  addText(slide, "7 FEATURES", {
    x: 10.95,
    y: 4.58,
    w: 1.5,
    h: 0.32,
    fontSize: 14,
    bold: true,
    color: C.accent2,
    align: "center",
    objectName: "Cover features metric",
  });
  addText(slide, "2 methods", {
    x: 10.95,
    y: 5.02,
    w: 1.5,
    h: 0.3,
    fontSize: 14,
    color: C.background2,
    align: "center",
    objectName: "Cover methods metric",
  });
  addText(slide, "ISSAM MEKNI  /  NIDHAL SADDOURI", {
    x: 0.86,
    y: 5.72,
    w: 5.8,
    h: 0.25,
    fontSize: 12,
    bold: true,
    color: C.background1,
    objectName: "Cover authors",
  });
  addNotes(slide, "Introduce the project: a matched comparison of classical and MapReduce K-Means on all cleaned household electricity observations.");
}

{
  const slide = addSlide("CONTENT", "Overview", "Contents");
  const topics = [
    ["01", "The question", "What does the comparison test?"],
    ["02", "Dataset & preparation", "From raw readings to seven features"],
    ["03", "Two implementations", "Lloyd updates in memory and MapReduce"],
    ["04", "Full-data experiment", "Matched settings and execution"],
    ["05", "Results & limits", "Quality, runtime, and interpretation"],
  ];
  topics.forEach((topic, index) => {
    const y = 1.45 + index * 0.92;
    addCard(slide, 0.75, y, 7.1, 0.72, C.background2, "Contents topic card");
    addText(slide, topic[0], {
      x: 0.98,
      y: y + 0.18,
      w: 0.55,
      h: 0.32,
      fontFace: FONT_HEAD,
      fontSize: 20,
      bold: true,
      color: index === 4 ? C.accent3 : C.accent1,
      objectName: "Contents index",
    });
    addText(slide, topic[1], {
      x: 1.72,
      y: y + 0.09,
      w: 2.2,
      h: 0.28,
      fontSize: 16,
      bold: true,
      objectName: "Contents topic",
    });
    addText(slide, topic[2], {
      x: 4.0,
      y: y + 0.2,
      w: 3.55,
      h: 0.24,
      fontSize: 12,
      color: C.text2,
      objectName: "Contents description",
    });
  });
  addCard(slide, 8.35, 1.45, 4.2, 4.95, C.text1, "Project snapshot card");
  addText(slide, "THE STUDY AT A GLANCE", {
    x: 8.72,
    y: 1.9,
    w: 3.4,
    h: 0.28,
    fontSize: 12,
    bold: true,
    color: C.accent2,
    charSpacing: 0.4,
    objectName: "Snapshot label",
  });
  addText(slide, "2.05M", {
    x: 8.72,
    y: 2.45,
    w: 2.7,
    h: 0.68,
    fontFace: FONT_HEAD,
    fontSize: 34,
    bold: true,
    color: C.background1,
    objectName: "Snapshot row count",
  });
  addText(slide, "retained records", {
    x: 8.72,
    y: 3.15,
    w: 2.7,
    h: 0.28,
    fontSize: 14,
    color: C.background2,
    objectName: "Snapshot row label",
  });
  addText(slide, "7", {
    x: 8.72,
    y: 3.75,
    w: 0.75,
    h: 0.6,
    fontFace: FONT_HEAD,
    fontSize: 30,
    bold: true,
    color: C.accent2,
    objectName: "Snapshot feature count",
  });
  addText(slide, "standardized measurements", {
    x: 9.5,
    y: 3.94,
    w: 2.55,
    h: 0.28,
    fontSize: 13,
    color: C.background2,
    objectName: "Snapshot feature label",
  });
  addText(slide, "2", {
    x: 8.72,
    y: 4.65,
    w: 0.75,
    h: 0.6,
    fontFace: FONT_HEAD,
    fontSize: 30,
    bold: true,
    color: C.accent3,
    objectName: "Snapshot method count",
  });
  addText(slide, "matched K-Means methods", {
    x: 9.5,
    y: 4.84,
    w: 2.55,
    h: 0.28,
    fontSize: 13,
    color: C.background2,
    objectName: "Snapshot method label",
  });
  addText(slide, "K = 2  /  seed 42", {
    x: 8.72,
    y: 5.63,
    w: 3.2,
    h: 0.32,
    fontSize: 15,
    bold: true,
    color: C.background1,
    objectName: "Snapshot configuration",
  });
  addNotes(slide, "Use this page as the roadmap. The following slides cover the question, data, methods, full-scale run, and the findings and caveats.");
}

addSection("The question");
{
  const slide = addSlide("CONTENT", "The question", "What should a fair comparison prove?");
  addText(slide, "Can MapReduce reproduce the classical result when both methods see the same full dataset?", {
    x: 0.78,
    y: 1.55,
    w: 5.1,
    h: 1.45,
    fontFace: FONT_HEAD,
    fontSize: 25,
    bold: true,
    breakLine: false,
    objectName: "Research question",
  });
  addText(slide, "This is an unsupervised clustering task: the data has no labels, so the comparison focuses on cluster assignments, centroids, WCSS, convergence, and elapsed time.", {
    x: 0.78,
    y: 3.22,
    w: 5.15,
    h: 1.32,
    fontSize: 16,
    color: C.text2,
    breakLine: false,
    objectName: "Research context",
  });
  const steps = [
    ["01", "Same observations", "2,049,280 cleaned rows"],
    ["02", "Same inputs", "7 standardized features"],
    ["03", "Same start", "Seeded initial centroids"],
  ];
  steps.forEach((step, index) => {
    const y = 1.45 + index * 1.48;
    addCard(slide, 6.55, y, 5.95, 1.12, C.background2, "Comparison control card");
    addDot(slide, 6.88, y + 0.28, 0.52, index === 2 ? C.accent3 : C.accent1);
    addText(slide, step[0], {
      x: 6.88,
      y: y + 0.42,
      w: 0.52,
      h: 0.18,
      fontSize: 10,
      bold: true,
      color: C.background1,
      align: "center",
      objectName: "Control step number",
    });
    addText(slide, step[1], {
      x: 7.65,
      y: y + 0.2,
      w: 2.05,
      h: 0.28,
      fontSize: 16,
      bold: true,
      objectName: "Control title",
    });
    addText(slide, step[2], {
      x: 9.72,
      y: y + 0.23,
      w: 2.45,
      h: 0.4,
      fontSize: 13,
      color: C.text2,
      objectName: "Control detail",
    });
  });
  addText(slide, "Success means agreement in the result, not a speedup claim.", {
    x: 6.57,
    y: 6.14,
    w: 5.9,
    h: 0.3,
    fontSize: 14,
    bold: true,
    color: C.accent1,
    objectName: "Comparison criterion",
  });
  addNotes(slide, "Emphasize controlled inputs. The objective is to compare implementations, not to infer labeled household types or claim distributed speedup.");
}

addSection("Data and methods");
{
  const slide = addSlide("CONTENT", "Data and methods", "From raw readings to a clustering matrix");
  addCard(slide, 0.75, 1.48, 5.0, 1.15, C.text1, "Raw data count card");
  addText(slide, "2,075,259", {
    x: 1.0,
    y: 1.72,
    w: 2.35,
    h: 0.52,
    fontFace: FONT_HEAD,
    fontSize: 28,
    bold: true,
    color: C.background1,
    objectName: "Raw data count",
  });
  addText(slide, "source records", {
    x: 3.45,
    y: 1.88,
    w: 1.9,
    h: 0.24,
    fontSize: 14,
    color: C.background2,
    objectName: "Raw data label",
  });
  addCard(slide, 0.75, 2.83, 5.0, 1.15, C.background2, "Removed rows count card");
  addText(slide, "-25,979", {
    x: 1.0,
    y: 3.08,
    w: 2.35,
    h: 0.52,
    fontFace: FONT_HEAD,
    fontSize: 28,
    bold: true,
    color: C.accent3,
    objectName: "Removed data count",
  });
  addText(slide, "missing or non-finite", {
    x: 3.45,
    y: 3.24,
    w: 2.0,
    h: 0.24,
    fontSize: 13,
    color: C.text2,
    objectName: "Removed data label",
  });
  addCard(slide, 0.75, 4.18, 5.0, 1.15, C.background2, "Clean data count card");
  addText(slide, "2,049,280", {
    x: 1.0,
    y: 4.43,
    w: 2.35,
    h: 0.52,
    fontFace: FONT_HEAD,
    fontSize: 28,
    bold: true,
    color: C.accent1,
    objectName: "Clean data count",
  });
  addText(slide, "observations retained", {
    x: 3.45,
    y: 4.59,
    w: 2.0,
    h: 0.24,
    fontSize: 13,
    color: C.text2,
    objectName: "Clean data label",
  });
  addText(slide, "Seven electrical measurements; date and time excluded. Each feature is z-score standardized.", {
    x: 0.78,
    y: 5.68,
    w: 4.95,
    h: 0.64,
    fontSize: 14,
    color: C.text2,
    breakLine: false,
    objectName: "Feature preparation summary",
  });
  addContainImage(
    slide,
    path.join(ROOT, "plots/dataset/feature_histograms.png"),
    6.05,
    1.47,
    6.55,
    4.85,
    "Raw feature distributions"
  );
  addText(slide, "Raw distributions (seeded sample of 200,000 rows)", {
    x: 6.18,
    y: 6.38,
    w: 6.1,
    h: 0.24,
    fontSize: 11,
    color: C.text2,
    align: "center",
    objectName: "Distribution figure caption",
  });
  addNotes(slide, "The original UCI file contains 2,075,259 records. Removing rows with missing or non-finite values in any selected feature leaves 2,049,280 rows. The displayed histograms use a seeded sample, while the benchmark uses the complete cleaned matrix.");
}

{
  const slide = addSlide("CONTENT", "Data and methods", "Two update paths, one objective");
  const cards = [
    {
      x: 0.75,
      title: "Classical K-Means",
      color: C.accent1,
      fill: C.background2,
      steps: [
        "Load the feature matrix in R",
        "Assign each row to its nearest centroid",
        "Recompute means and repeat to convergence",
      ],
      backend: "In-memory R",
    },
    {
      x: 6.85,
      title: "MapReduce K-Means",
      color: C.accent2,
      fill: C.background2,
      steps: [
        "Map rows to the nearest centroid",
        "Shuffle cluster counts and feature sums",
        "Reduce statistics; driver updates centroids",
      ],
      backend: "rmr2 / Hadoop Streaming",
    },
  ];
  cards.forEach((card) => {
    addCard(slide, card.x, 1.52, 5.72, 4.65, card.fill, "Algorithm comparison card");
    addText(slide, card.title, {
      x: card.x + 0.32,
      y: 1.86,
      w: 4.95,
      h: 0.42,
      fontFace: FONT_HEAD,
      fontSize: 23,
      bold: true,
      color: card.color,
      objectName: "Algorithm name",
    });
    card.steps.forEach((step, index) => {
      const y = 2.65 + index * 0.83;
      addDot(slide, card.x + 0.35, y, 0.38, card.color);
      addText(slide, `${index + 1}`, {
        x: card.x + 0.35,
        y: y + 0.11,
        w: 0.38,
        h: 0.16,
        fontSize: 10,
        bold: true,
        color: C.background1,
        align: "center",
        objectName: "Algorithm step number",
      });
      addText(slide, step, {
        x: card.x + 0.92,
        y: y - 0.01,
        w: 4.35,
        h: 0.45,
        fontSize: 15,
        color: C.text1,
        objectName: "Algorithm step",
      });
    });
    addText(slide, card.backend, {
      x: card.x + 0.35,
      y: 5.52,
      w: 4.9,
      h: 0.28,
      fontSize: 12,
      bold: true,
      color: C.text2,
      objectName: "Algorithm backend",
    });
  });
  addText(slide, "Matched initialization • K = 2 • tolerance 10^-6 • maximum 100 iterations", {
    x: 0.85,
    y: 6.43,
    w: 11.6,
    h: 0.3,
    fontSize: 14,
    bold: true,
    color: C.text1,
    align: "center",
    objectName: "Shared algorithm settings",
  });
  addNotes(slide, "The classical implementation holds the matrix in memory. MapReduce emits sufficient statistics by cluster and starts a Hadoop job on each update iteration. Both use the same Lloyd objective and initialization.");
}

addSection("Experiment and findings");
{
  const slide = addSlide("CONTENT", "Experiment and findings", "Full-data experiment");
  const metrics = [
    ["2,049,280", "observations", C.accent1],
    ["7", "standardized features", C.accent2],
    ["K = 2", "shared clusters", C.accent3],
    ["9", "iterations to convergence", C.accent4],
  ];
  metrics.forEach((metric, index) => {
    const x = 0.78 + (index % 2) * 3.55;
    const y = 1.55 + Math.floor(index / 2) * 1.65;
    addCard(slide, x, y, 3.15, 1.32, C.background2, "Experiment metric card");
    addText(slide, metric[0], {
      x: x + 0.24,
      y: y + 0.2,
      w: 2.65,
      h: 0.48,
      fontFace: FONT_HEAD,
      fontSize: 27,
      bold: true,
      color: metric[2],
      objectName: "Experiment metric",
    });
    addText(slide, metric[1], {
      x: x + 0.24,
      y: y + 0.78,
      w: 2.65,
      h: 0.24,
      fontSize: 13,
      color: C.text2,
      objectName: "Experiment metric label",
    });
  });
  addCard(slide, 8.25, 1.55, 4.25, 3.05, C.text1, "Execution environment card");
  addText(slide, "RUN CONFIGURATION", {
    x: 8.6,
    y: 1.92,
    w: 3.4,
    h: 0.26,
    fontSize: 12,
    bold: true,
    color: C.accent2,
    objectName: "Configuration heading",
  });
  addText(slide, "Seed 42\nTolerance 1e-6\nMax iterations 100\nOne run per method", {
    x: 8.6,
    y: 2.42,
    w: 3.25,
    h: 1.48,
    fontSize: 16,
    color: C.background1,
    breakLine: false,
    objectName: "Configuration details",
  });
  addText(slide, "Hadoop local runner", {
    x: 0.85,
    y: 5.35,
    w: 5.65,
    h: 0.4,
    fontSize: 20,
    bold: true,
    color: C.accent1,
    objectName: "Backend label",
  });
  addText(slide, "Measures real Hadoop Streaming job overhead, but does not represent a multi-node cluster.", {
    x: 0.85,
    y: 5.88,
    w: 7.0,
    h: 0.54,
    fontSize: 14,
    color: C.text2,
    breakLine: false,
    objectName: "Backend caveat",
  });
  addText(slide, "The elbow heuristic selected K = 2 from a 1,000-row sample.", {
    x: 8.25,
    y: 5.12,
    w: 4.15,
    h: 0.5,
    fontSize: 13,
    color: C.text2,
    breakLine: false,
    objectName: "K selection caveat",
  });
  addNotes(slide, "The full-data benchmark uses K=2 selected by the project's endpoint-line elbow heuristic from a 1,000-row sample. Each method was run once, so these timings are single-run observations rather than repeated-run averages.");
}

{
  const slide = addSlide("CONTENT", "Experiment and findings", "Same partition, very different runtime");
  addText(slide, "Elapsed time in seconds (logarithmic axis)", {
    x: 0.85,
    y: 1.42,
    w: 6.6,
    h: 0.3,
    fontSize: 14,
    bold: true,
    color: C.text2,
    objectName: "Runtime chart subtitle",
  });
  slide.addChart(
    pptx.ChartType.bar,
    [{
      name: "Elapsed time",
      labels: ["Classical R", "MapReduce / Hadoop"],
      values: [classicSeconds, mapreduceSeconds],
    }],
    {
      x: 0.7,
      y: 1.82,
      w: 7.2,
      h: 4.25,
      chartColors: [THEME.colors.accent1],
      showLegend: false,
      showTitle: false,
      showValue: true,
      dataLabelPosition: "outEnd",
      dataLabelColor: C.text1,
      dataLabelFormatCode: "0.0",
      valAxisLogScaleBase: 10,
      valAxisMinVal: 1,
      valAxisMaxVal: 1000,
      valAxisLabelFontFace: "+mn-lt",
      valAxisLabelFontSize: 11,
      valAxisLabelColor: C.text2,
      valAxisTitle: "Seconds",
      valAxisTitleFontFace: "+mn-lt",
      valAxisTitleFontSize: 12,
      valAxisTitleColor: C.text2,
      catAxisLabelFontFace: "+mn-lt",
      catAxisLabelFontSize: 13,
      catAxisLabelColor: C.text1,
      valGridLine: { color: THEME.colors.lt2, size: 1 },
      catGridLine: { style: "none" },
      showCatName: false,
      showSerName: false,
      showValAxisTitle: true,
      showCatAxisTitle: false,
      showBorder: false,
    }
  );

  addCard(slide, 8.25, 1.57, 4.25, 1.25, C.background2, "Runtime result card");
  addText(slide, `${classicSeconds.toFixed(3)} s`, {
    x: 8.58,
    y: 1.83,
    w: 1.95,
    h: 0.43,
    fontFace: FONT_HEAD,
    fontSize: 25,
    bold: true,
    color: C.accent1,
    objectName: "Classical runtime",
  });
  addText(slide, "classical", {
    x: 10.55,
    y: 1.92,
    w: 1.5,
    h: 0.25,
    fontSize: 13,
    color: C.text2,
    objectName: "Classical runtime label",
  });
  addCard(slide, 8.25, 3.02, 4.25, 1.25, C.background2, "Runtime result card");
  addText(slide, `${mapreduceSeconds.toFixed(1)} s`, {
    x: 8.58,
    y: 3.28,
    w: 1.95,
    h: 0.43,
    fontFace: FONT_HEAD,
    fontSize: 25,
    bold: true,
    color: C.accent3,
    objectName: "MapReduce runtime",
  });
  addText(slide, "MapReduce", {
    x: 10.55,
    y: 3.37,
    w: 1.5,
    h: 0.25,
    fontSize: 13,
    color: C.text2,
    objectName: "MapReduce runtime label",
  });
  addCard(slide, 8.25, 4.48, 4.25, 1.26, C.text1, "Quality result card");
  addText(slide, "Same result", {
    x: 8.6,
    y: 4.72,
    w: 3.4,
    h: 0.33,
    fontFace: FONT_HEAD,
    fontSize: 21,
    bold: true,
    color: C.background1,
    objectName: "Quality agreement heading",
  });
  addText(slide, "9 iterations • WCSS difference = 0\nCentroid RMSE = 1.4e-15", {
    x: 8.6,
    y: 5.15,
    w: 3.55,
    h: 0.48,
    fontSize: 12,
    color: C.background2,
    breakLine: false,
    objectName: "Quality agreement details",
  });
  addText(slide, `MapReduce took ${runtimeRatio.toFixed(0)}x longer in this local run; job launch and staging dominate.`, {
    x: 0.85,
    y: 6.35,
    w: 11.65,
    h: 0.3,
    fontSize: 14,
    bold: true,
    color: C.text1,
    align: "center",
    objectName: "Runtime interpretation",
  });
  addNotes(slide, "Classical elapsed time was 3.055 seconds and MapReduce elapsed time was 485.978 seconds. Both methods converged in nine iterations and produced the same assignments and WCSS. The Hadoop local runner includes staging and repeated job overhead; this is not evidence against a suitably configured multi-node cluster.");
}

{
  const slide = addSlide("CONTENT", "Experiment and findings", "Two clusters, contrasting profiles");
  addText(slide, "Membership across the complete dataset", {
    x: 0.85,
    y: 1.42,
    w: 5.25,
    h: 0.3,
    fontSize: 14,
    bold: true,
    color: C.text2,
    objectName: "Cluster chart subtitle",
  });
  slide.addChart(
    pptx.ChartType.bar,
    [{
      name: "Observations",
      labels: clusterRows.map((row) => `Cluster ${row.cluster}`),
      values: clusterRows.map((row) => row.observations),
    }],
    {
      x: 0.68,
      y: 1.8,
      w: 5.4,
      h: 3.9,
      chartColors: [THEME.colors.accent4],
      showLegend: false,
      showTitle: false,
      showValue: true,
      dataLabelPosition: "outEnd",
      dataLabelColor: C.text1,
      dataLabelFormatCode: "#,##0",
      valAxisMinVal: 0,
      valAxisMaxVal: 1500000,
      valAxisMajorUnit: 500000,
      valAxisLabelFontFace: "+mn-lt",
      valAxisLabelFontSize: 10,
      valAxisLabelColor: C.text2,
      catAxisLabelFontFace: "+mn-lt",
      catAxisLabelFontSize: 13,
      catAxisLabelColor: C.text1,
      valGridLine: { color: THEME.colors.lt2, size: 1 },
      catGridLine: { style: "none" },
      showCatName: false,
      showSerName: false,
      showValAxisTitle: false,
      showCatAxisTitle: false,
      showBorder: false,
    }
  );
  addText(slide, `${clusterShare(clusterRows[0].observations)}  /  ${clusterShare(clusterRows[1].observations)}`, {
    x: 1.0,
    y: 5.74,
    w: 4.8,
    h: 0.28,
    fontSize: 14,
    bold: true,
    color: C.accent1,
    align: "center",
    objectName: "Cluster share labels",
  });
  addContainImage(
    slide,
    path.join(ROOT, "plots/clusters/centroid_comparison.png"),
    6.3,
    1.55,
    6.2,
    3.95,
    "Standardized centroid profile chart"
  );
  addText(slide, "Cluster 1 centers higher on active power, current, and sub-metering 3; Cluster 2 centers higher on voltage.", {
    x: 6.55,
    y: 5.72,
    w: 5.7,
    h: 0.64,
    fontSize: 13,
    color: C.text2,
    breakLine: false,
    align: "center",
    objectName: "Cluster profile interpretation",
  });
  addText(slide, "The 2D scatter is only a view of active power and voltage; clustering used all seven features.", {
    x: 0.82,
    y: 6.45,
    w: 11.65,
    h: 0.24,
    fontSize: 11,
    color: C.text2,
    align: "center",
    objectName: "Cluster projection caveat",
  });
  addNotes(slide, "The cluster sizes are 785,749 and 1,263,531 observations. The centroid graph is in standardized units. Interpret these as feature profiles, not validated household behavior categories. The project's 2D plot shows only two of the seven clustering dimensions.");
}

addSection("Conclusion");
{
  const slide = addSlide("DARK", "Conclusion", "What the experiment tells us");
  const takeaways = [
    ["Agreement", "Both implementations converged to the same full-data partition."],
    ["Trade-off", "The local Hadoop run was much slower because it launched repeated jobs."],
    ["Next test", "Use a documented multi-node cluster and repeated runs to evaluate scalability."],
  ];
  takeaways.forEach((item, index) => {
    const y = 2.2 + index * 1.15;
    addDot(slide, 0.95, y + 0.03, 0.48, index === 1 ? C.accent2 : C.accent1);
    addText(slide, `${index + 1}`, {
      x: 0.95,
      y: y + 0.18,
      w: 0.48,
      h: 0.16,
      fontSize: 10,
      bold: true,
      color: C.background1,
      align: "center",
      objectName: "Takeaway number",
    });
    addText(slide, item[0], {
      x: 1.7,
      y,
      w: 1.75,
      h: 0.32,
      fontFace: FONT_HEAD,
      fontSize: 19,
      bold: true,
      color: C.accent2,
      objectName: "Takeaway heading",
    });
    addText(slide, item[1], {
      x: 3.45,
      y,
      w: 8.3,
      h: 0.62,
      fontSize: 16,
      color: C.background1,
      breakLine: false,
      objectName: "Takeaway detail",
    });
  });
  addText(slide, "Data: UCI Machine Learning Repository, Individual Household Electric Power Consumption, DOI 10.24432/C58K54", {
    x: 0.86,
    y: 6.23,
    w: 11.65,
    h: 0.35,
    fontSize: 11,
    color: C.background2,
    breakLine: false,
    objectName: "Dataset citation",
  });
  addNotes(slide, "Close with the distinction between implementation validation and distributed-performance evaluation. The dataset reference is UCI Machine Learning Repository, DOI 10.24432/C58K54.");
}

async function applyTheme(filePath) {
  const zip = await JSZip.loadAsync(fs.readFileSync(filePath));
  const themePath = "ppt/theme/theme1.xml";
  const themeFile = zip.file(themePath);
  if (!themeFile) throw new Error(`Missing PowerPoint theme part: ${themePath}`);
  const xml = await themeFile.async("string");
  const colorEntries = [
    ["dk1", THEME.colors.dk1],
    ["lt1", THEME.colors.lt1],
    ["dk2", THEME.colors.dk2],
    ["lt2", THEME.colors.lt2],
    ["accent1", THEME.colors.accent1],
    ["accent2", THEME.colors.accent2],
    ["accent3", THEME.colors.accent3],
    ["accent4", THEME.colors.accent4],
    ["accent5", THEME.colors.accent5],
    ["accent6", THEME.colors.accent6],
    ["hlink", THEME.colors.hlink],
    ["folHlink", THEME.colors.folHlink],
  ];
  const colorScheme = `<a:clrScheme name="${THEME.name}">${colorEntries
    .map(([name, color]) => `<a:${name}><a:srgbClr val="${color}"/></a:${name}>`)
    .join("")}</a:clrScheme>`;
  const updatedXml = xml.replace(/<a:clrScheme\b[^>]*>[\s\S]*?<\/a:clrScheme>/, colorScheme);
  if (updatedXml === xml) throw new Error("Could not update the PowerPoint theme color scheme.");
  zip.file(themePath, updatedXml);
  fs.writeFileSync(
    filePath,
    await zip.generateAsync({ type: "nodebuffer", compression: "DEFLATE", compressionOptions: { level: 6 } })
  );
}

async function main() {
  await pptx.writeFile({ fileName: OUTPUT });
  await applyTheme(OUTPUT);
  console.log(`Created ${OUTPUT}`);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
