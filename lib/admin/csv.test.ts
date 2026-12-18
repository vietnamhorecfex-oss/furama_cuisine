import { describe, expect, it } from 'vitest';
import { csvCell, toCsv } from './csv';

describe('csv', () => {
  it('quotes, doubles quotes, and keeps a formula as text', () => {
    expect(csvCell('Phố "Cuốn"')).toBe('"Phố ""Cuốn"""');
    expect(csvCell('=HYPERLINK("x")')).toBe(`"'=HYPERLINK(""x"")"`);
    expect(csvCell(-5)).toBe(`"'-5"`);
    expect(csvCell(null)).toBe('""');
  });

  it('starts with a BOM and ends each line with CRLF', () => {
    expect(toCsv([['a', 1], ['b', null]])).toBe('﻿"a","1"\r\n"b",""\r\n');
  });
});
