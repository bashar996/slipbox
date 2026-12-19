// Writes a one-page PDF with a highlight annotation over its first line, for the import test.
export function testPdf() {
  const text = 'BT /F1 14 Tf 72 700 Td (Rituals make critique safe enough to disagree.) Tj 0 -24 Td (This second line is not highlighted.) Tj ET';
  const objs = [
    '<< /Type /Catalog /Pages 2 0 R /PageLabels << /Nums [0 << /S /D /St 12 >>] >> >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R /Annots [6 0 R] >>',
    `<< /Length ${text.length} >>\nstream\n${text}\nendstream`,
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    '<< /Type /Annot /Subtype /Highlight /Rect [70 695 430 716] /QuadPoints [70 716 430 716 70 695 430 695] /Contents (the key line) /C [1 1 0] >>',
    '<< /Title (Team Rituals) /Author (A. Writer) >>'
  ];
  let out = '%PDF-1.4\n'; const offs = [];
  objs.forEach((o, i) => { offs.push(out.length); out += `${i + 1} 0 obj\n${o}\nendobj\n`; });
  const xref = out.length;
  out += `xref\n0 ${objs.length + 1}\n0000000000 65535 f \n` + offs.map(o => String(o).padStart(10, '0') + ' 00000 n \n').join('');
  out += `trailer\n<< /Size ${objs.length + 1} /Root 1 0 R /Info 7 0 R >>\nstartxref\n${xref}\n%%EOF\n`;
  return Buffer.from(out, 'latin1');
}
