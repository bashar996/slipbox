// Reads a PDF's highlight annotations with pdf.js, in the page (loaded only when a PDF is opened).
// Returns what highlights.js needs: per page, the highlights' quads and comments, and the text items.
import { pdfHighlightsFromPages } from './highlights.js';

export async function readPdfHighlights(bytes, name) {
  const pdfjs = await import('pdfjs-dist');
  const worker = (await import('pdfjs-dist/build/pdf.worker.min.mjs?url')).default;
  pdfjs.GlobalWorkerOptions.workerSrc = worker;
  const doc = await pdfjs.getDocument({ data: bytes, isEvalSupported: false, disableFontFace: true, useSystemFonts: false }).promise;
  const labels = await doc.getPageLabels().catch(() => null);
  const meta = await doc.getMetadata().catch(() => null);
  const pages = [];
  for (let i = 1; i <= doc.numPages; i++) {
    const page = await doc.getPage(i);
    const annotations = (await page.getAnnotations()).filter(a => a.subtype === 'Highlight' || a.subtype === 'Underline')
      .map(a => ({ quadPoints: a.quadPoints ? Array.from(a.quadPoints) : [], rect: a.rect, contents: (a.contentsObj && a.contentsObj.str) || a.contents || '' }));
    if (!annotations.length) continue;
    const tc = await page.getTextContent();
    const items = tc.items.filter(it => it.str && it.str.trim()).map(it => ({ str: it.str, x: it.transform[4], y: it.transform[5], w: it.width, h: it.height || Math.abs(it.transform[3]) }));
    pages.push({ number: i, label: labels ? labels[i - 1] : String(i), annotations, items });
  }
  const info = (meta && meta.info) || {};
  const title = (info.Title && String(info.Title).trim()) || name.replace(/\.pdf$/i, '');
  return pdfHighlightsFromPages(pages, title, (info.Author && String(info.Author).trim()) || '');
}
