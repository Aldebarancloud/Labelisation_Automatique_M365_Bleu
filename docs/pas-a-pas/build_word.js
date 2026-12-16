#!/usr/bin/env node
/*
 * Génère un guide Word modifiable par sujet (docs/pas-a-pas/word/Pxx-....docx) depuis pas-a-pas.json.
 * Une capture docs/pas-a-pas/captures/Pxx-nn.png est intégrée si elle existe ; sinon un cadre « Capture à insérer ».
 *
 *     node docs/pas-a-pas/build_word.js          (paquet npm « docx »)
 */
const fs = require("fs");
const path = require("path");
const {
  Document, Packer, Paragraph, TextRun, ImageRun, Table, TableRow, TableCell, WidthType, ShadingType,
  BorderStyle, AlignmentType, HeadingLevel, Header, Footer, PageNumber, LevelFormat, TabStopType,
} = require("docx");

const DIR = __dirname;
const OUT = path.join(DIR, "word");
const data = JSON.parse(fs.readFileSync(path.join(DIR, "pas-a-pas.json"), "utf8"));
const NAVY = "1F3864", GREY = "F2F2F2", BORDER = "BFBFBF";
const PAGE_W = 11906, MARGIN = 1134, CONTENT_W = PAGE_W - 2 * MARGIN; // A4, marges 2 cm

function slug(s) {
  const t = s.titre.normalize("NFKD").replace(/[̀-ͯ]/g, "").replace(/[^A-Za-z0-9]+/g, "-").replace(/^-|-$/g, "");
  return `${s.id}-${t}`;
}

function captureIds(s) {
  let n = 0;
  return s.etapes.map((e) => (e.capture ? `${s.id}-${String(++n).padStart(2, "0")}` : null));
}

function pngSize(buf) { return { w: buf.readUInt32BE(16), h: buf.readUInt32BE(20) }; }

const border = { style: BorderStyle.SINGLE, size: 4, color: BORDER };
const borders = { top: border, bottom: border, left: border, right: border };

function cell(text, width, opts = {}) {
  return new TableCell({
    width: { size: width, type: WidthType.DXA },
    borders,
    shading: opts.fill ? { fill: opts.fill, type: ShadingType.CLEAR, color: "auto" } : undefined,
    margins: { top: 60, bottom: 60, left: 100, right: 100 },
    children: [new Paragraph({ children: [new TextRun({ text, bold: !!opts.bold, color: opts.color, size: 20 })] })],
  });
}

function infoTable(s) {
  const w1 = 2400, w2 = CONTENT_W - w1;
  const rows = [
    ["Objectif", s.objectif],
    ["Tests de recette", s.tests.join(", ")],
    ["Comptes", s.comptes.join(", ")],
    ["Documents d'essai", s.documents.length ? s.documents.join(", ") + " (dossier tests/documents du dépôt)" : "aucun"],
    ["Vidéo", `${s.video.id} — durée visée ${s.video.duree}`],
  ];
  return new Table({
    width: { size: CONTENT_W, type: WidthType.DXA },
    columnWidths: [w1, w2],
    rows: rows.map(([k, v]) => new TableRow({ children: [cell(k, w1, { bold: true, fill: GREY }), cell(v, w2)] })),
  });
}

function captureBlock(id) {
  const file = path.join(DIR, "captures", `${id}.png`);
  if (fs.existsSync(file)) {
    const buf = fs.readFileSync(file);
    const { w, h } = pngSize(buf);
    const maxW = 600; // pixels à l'affichage (≈ 15,9 cm)
    const width = Math.min(maxW, w), height = Math.round((h * width) / w);
    return [
      new Paragraph({ alignment: AlignmentType.CENTER, spacing: { before: 120 }, children: [new ImageRun({ type: "png", data: buf, transformation: { width, height }, altText: { title: id, description: `Capture ${id}`, name: id } })] }),
      new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 200 }, children: [new TextRun({ text: `Capture ${id}`, italics: true, size: 18, color: "595959" })] }),
    ];
  }
  const dash = { style: BorderStyle.DASHED, size: 6, color: "A6A6A6", space: 8 };
  return [new Paragraph({
    alignment: AlignmentType.CENTER,
    spacing: { before: 160, after: 240 },
    border: { top: dash, bottom: dash, left: dash, right: dash },
    shading: { fill: "FAFAFA", type: ShadingType.CLEAR, color: "auto" },
    children: [new TextRun({ text: `Capture ${id} — à insérer (captures/${id}.png)`, italics: true, color: "7F7F7F", size: 20 })],
  })];
}

function stepBlocks(s) {
  const ids = captureIds(s);
  const out = [];
  s.etapes.forEach((e, i) => {
    out.push(new Paragraph({ heading: HeadingLevel.HEADING_2, children: [new TextRun(`Étape ${i + 1}`)] }));
    out.push(new Paragraph({ spacing: { after: 80 }, children: [new TextRun({ text: e.action })] }));
    out.push(new Paragraph({
      spacing: { after: 120 },
      shading: { fill: "EAF1FB", type: ShadingType.CLEAR, color: "auto" },
      border: { left: { style: BorderStyle.SINGLE, size: 18, color: NAVY, space: 6 } },
      children: [new TextRun({ text: "Résultat attendu : ", bold: true }), new TextRun(e.attendu)],
    }));
    out.push(new Paragraph({ spacing: { after: 120 }, children: [new TextRun({ text: "Constaté :  ☐ conforme   ☐ non conforme   Commentaire : ", size: 20, color: "404040" })] }));
    if (ids[i]) out.push(...captureBlock(ids[i]));
  });
  return out;
}

function build(s) {
  const vfile = path.join(DIR, "videos", `${s.video.id}.mp4`);
  const children = [
    new Paragraph({ heading: HeadingLevel.TITLE, children: [new TextRun(`${s.id} — ${s.titre}`)] }),
    new Paragraph({ spacing: { after: 200 }, children: [new TextRun({ text: "Lab labellisation automatique — Microsoft 365 / Bleu — pas-à-pas", color: "595959" })] }),
    infoTable(s),
    new Paragraph({ heading: HeadingLevel.HEADING_1, children: [new TextRun("Étapes")] }),
    ...stepBlocks(s),
    new Paragraph({ heading: HeadingLevel.HEADING_1, children: [new TextRun("Vidéo d'usage")] }),
    new Paragraph({ children: [new TextRun(fs.existsSync(vfile)
      ? `${s.video.id}.mp4 (dossier docs/pas-a-pas/videos du dépôt), durée ${s.video.duree}.`
      : `${s.video.id} — à enregistrer sur le tenant, durée visée ${s.video.duree}.`)] }),
    ...s.video.plan.map((p) => new Paragraph({ numbering: { reference: "nums", level: 0 }, children: [new TextRun(p)] })),
    new Paragraph({ heading: HeadingLevel.HEADING_1, children: [new TextRun("Points d'attention")] }),
    ...s.attention.map((a) => new Paragraph({ numbering: { reference: "bullets", level: 0 }, children: [new TextRun(a)] })),
  ];
  return new Document({
    creator: "Lab labellisation automatique",
    title: `${s.id} — ${s.titre}`,
    styles: {
      default: { document: { run: { font: "Calibri", size: 22 } } },
      paragraphStyles: [
        { id: "Title", name: "Title", basedOn: "Normal", next: "Normal", run: { font: "Calibri", size: 40, bold: true, color: NAVY }, paragraph: { spacing: { before: 0, after: 80 }, keepNext: true } },
        { id: "Heading1", name: "Heading 1", basedOn: "Normal", next: "Normal", quickFormat: true, run: { font: "Calibri", size: 30, bold: true, color: NAVY }, paragraph: { spacing: { before: 320, after: 140 }, keepNext: true, outlineLevel: 0 } },
        { id: "Heading2", name: "Heading 2", basedOn: "Normal", next: "Normal", quickFormat: true, run: { font: "Calibri", size: 24, bold: true, color: "2F5496" }, paragraph: { spacing: { before: 240, after: 80 }, keepNext: true, outlineLevel: 1 } },
      ],
    },
    numbering: {
      config: [
        { reference: "bullets", levels: [{ level: 0, format: LevelFormat.BULLET, text: "•", alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 720, hanging: 360 } } } }] },
        { reference: "nums", levels: [{ level: 0, format: LevelFormat.DECIMAL, text: "%1.", alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 720, hanging: 360 } } } }] },
      ],
    },
    sections: [{
      properties: { page: { size: { width: PAGE_W, height: 16838 }, margin: { top: MARGIN, bottom: MARGIN, left: MARGIN, right: MARGIN } } },
      headers: { default: new Header({ children: [new Paragraph({ alignment: AlignmentType.RIGHT, children: [new TextRun({ text: `Lab labellisation automatique — ${s.id}`, size: 16, color: "7F7F7F" })] })] }) },
      footers: { default: new Footer({ children: [new Paragraph({ alignment: AlignmentType.CENTER, children: [new TextRun({ children: ["Page ", PageNumber.CURRENT, " / ", PageNumber.TOTAL_PAGES], size: 16, color: "7F7F7F" })] })] }) },
      children,
    }],
  });
}

(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  for (const s of data.sujets) {
    const buf = await Packer.toBuffer(build(s));
    fs.writeFileSync(path.join(OUT, `${slug(s)}.docx`), buf);
  }
  console.log(`${data.sujets.length} guides Word générés dans ${OUT}`);
})();
