/** One CSV cell: quoted, and a leading = + - @ tab or CR made text, so a spreadsheet never runs it as a formula. */
export const csvCell = (value: string | number | null): string => {
  const text = value === null ? '' : String(value);
  return `"${(/^[=+\-@\t\r]/.test(text) ? `'${text}` : text).replaceAll('"', '""')}"`;
};

/** Rows to a CSV Excel opens as UTF-8 (the BOM), CRLF between lines. */
export const toCsv = (rows: readonly (readonly (string | number | null)[])[]): string => `﻿${rows.map((r) => r.map(csvCell).join(',')).join('\r\n')}\r\n`;
