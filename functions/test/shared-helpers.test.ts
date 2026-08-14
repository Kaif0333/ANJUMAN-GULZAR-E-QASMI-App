/**
 * The text normalisation every callable runs its input through
 * (functions/src/shared.ts, docs/04 §1).
 *
 * Stored text has to compare equal regardless of which keyboard typed it:
 * an Urdu keyboard emits Eastern Arabic-Indic digits, and a bidi-aware one
 * wraps mixed-direction text in invisible control characters. Neither is ever
 * persisted, or two records for one person stop matching.
 */
import { describe, expect, it } from 'vitest';
import { cleanString, stripBidi, toAsciiDigits } from '../src/shared';

describe('toAsciiDigits', () => {
  it('folds Arabic-Indic and Extended Arabic-Indic digits to ASCII', () => {
    expect(toAsciiDigits('٠١٢٣٤٥٦٧٨٩')).toBe('0123456789');
    expect(toAsciiDigits('۰۱۲۳۴۵۶۷۸۹')).toBe('0123456789');
    expect(toAsciiDigits('+٩١٩٨٧٦٥٤٣٢١٠')).toBe('+919876543210');
  });

  it('leaves ASCII and non-digit text alone', () => {
    expect(toAsciiDigits('+919876543210')).toBe('+919876543210');
    expect(toAsciiDigits('انجمن گلزار قاسمی')).toBe('انجمن گلزار قاسمی');
  });
});

describe('stripBidi', () => {
  it('removes the invisible direction controls', () => {
    expect(stripBidi('‎12 Chowk‏')).toBe('12 Chowk');
    expect(stripBidi('⁦Allahabad⁩')).toBe('Allahabad');
  });
});

describe('cleanString', () => {
  it('normalises, trims and returns', () => {
    expect(cleanString('  ‎Mohammed Kazim  ', 60)).toBe('Mohammed Kazim');
    expect(cleanString('٩٨٧٦٥٤٣٢١٠', 32)).toBe('9876543210');
  });

  it('refuses anything that is not a usable string', () => {
    for (const value of [undefined, null, 42, {}, '', '   ', 'x'.repeat(61)]) {
      expect(() => cleanString(value, 60)).toThrowError(
        expect.objectContaining({ code: 'invalid-argument', message: 'bad_field' }),
      );
    }
  });
});
