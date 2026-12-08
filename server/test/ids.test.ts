import { existsSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, expect, it } from 'vitest';
import { checkChar, formatId, generateId, ID_ALPHABET, isValidId } from '../src/core/ids';
import { seededRandom } from './helpers';

const VECTORS = join(dirname(fileURLToPath(import.meta.url)), '..', '..', 'protocol', 'vectors', 'ids.json');
const haveVectors = existsSync(VECTORS);

describe('user ids', () => {
  it('alphabet has 31 symbols without 0 O 1 I L', () => {
    expect(ID_ALPHABET).toHaveLength(31);
    for (const c of '0O1IL') expect(ID_ALPHABET).not.toContain(c);
  });

  it('generated ids are 9 characters from the alphabet with a valid check character', () => {
    const random = seededRandom(42);
    for (let i = 0; i < 2000; i++) {
      const id = generateId(random);
      expect(id).toMatch(/^[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{9}$/);
      expect(checkChar(id.slice(0, 8))).toBe(id[8]);
      expect(isValidId(id)).toBe(true);
    }
  });

  it('uses only bytes below 248 (no modulo bias)', () => {
    // A source that yields 255 first: those bytes must be skipped, not mapped.
    let calls = 0;
    const id = generateId((n) => {
      calls++;
      return new Uint8Array(n).fill(calls === 1 ? 255 : 0);
    });
    expect(id.slice(0, 8)).toBe('22222222');
    expect(calls).toBe(2);
  });

  it('check character follows the formula in spec section 2', () => {
    // Recompute independently: check = alphabet[(31 - sum(i * val(ci)) mod 31) mod 31]
    const body = 'K7P29QX4';
    let sum = 0;
    for (let i = 1; i <= 8; i++) sum += i * ID_ALPHABET.indexOf(body[i - 1]!);
    expect(checkChar(body)).toBe(ID_ALPHABET[(31 - (sum % 31)) % 31]);
  });

  it('catches every single wrong character and every swap of two neighbours', () => {
    const random = seededRandom(7);
    for (let n = 0; n < 50; n++) {
      const id = generateId(random);
      for (let i = 0; i < 9; i++) {
        for (const c of ID_ALPHABET) {
          if (c === id[i]) continue;
          expect(isValidId(id.slice(0, i) + c + id.slice(i + 1))).toBe(false);
        }
      }
      for (let i = 0; i < 8; i++) {
        if (id[i] === id[i + 1]) continue;
        const swapped = id.slice(0, i) + id[i + 1] + id[i] + id.slice(i + 2);
        expect(isValidId(swapped)).toBe(false);
      }
    }
  });

  it('rejects lower case, dashes, wrong length and non-strings', () => {
    const id = generateId(seededRandom(3));
    expect(isValidId(id.toLowerCase())).toBe(false);
    expect(isValidId(formatId(id))).toBe(false);
    expect(formatId(id)).toMatch(/^.{3}-.{3}-.{3}$/);
    expect(isValidId(id.slice(0, 8))).toBe(false);
    expect(isValidId(id + '2')).toBe(false);
    expect(isValidId(123456789)).toBe(false);
    expect(isValidId(undefined)).toBe(false);
  });
});

// Reads ../protocol/vectors/ids.json when it exists; otherwise the test is reported as skipped.
describe.skipIf(!haveVectors)(`protocol vectors ids.json${haveVectors ? '' : ' (SKIPPED: ../protocol/vectors/ids.json not present)'}`, () => {
  it('matches every valid and invalid vector', () => {
    const v = JSON.parse(readFileSync(VECTORS, 'utf8')) as {
      alphabet: string;
      valid: { body: string; check: string }[];
      invalid: { input: string; problem: string }[];
    };
    expect(v.alphabet).toBe(ID_ALPHABET);
    expect(v.valid.length).toBeGreaterThan(0);
    for (const { body, check } of v.valid) {
      expect(checkChar(body), body).toBe(check);
      expect(isValidId(body + check), body + check).toBe(true);
    }
    expect(v.invalid.length).toBeGreaterThan(0);
    for (const { input, problem } of v.invalid) {
      expect(isValidId(input), `${input} (${problem})`).toBe(false);
    }
  });
});
