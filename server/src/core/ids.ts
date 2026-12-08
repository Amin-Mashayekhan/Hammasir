// User ids (spec section 2): 8 characters from a 31-symbol alphabet plus one check character.

import type { RandomBytes } from './types';

export const ID_ALPHABET = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
const BODY_LENGTH = 8;
const ID_RE = /^[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{9}$/;

/** check = alphabet[(31 - (sum i*val(ci) for i = 1..8) mod 31) mod 31] */
export function checkChar(body: string): string {
  if (body.length !== BODY_LENGTH) throw new Error('id body must be 8 characters');
  let sum = 0;
  for (let i = 0; i < BODY_LENGTH; i++) {
    const v = ID_ALPHABET.indexOf(body[i]!);
    if (v < 0) throw new Error('character outside the id alphabet');
    sum += (i + 1) * v;
  }
  return ID_ALPHABET[(31 - (sum % 31)) % 31]!;
}

/** Wire form: 9 characters, upper case, no dashes, valid check character. */
export function isValidId(id: unknown): id is string {
  if (typeof id !== 'string' || !ID_RE.test(id)) return false;
  return checkChar(id.slice(0, BODY_LENGTH)) === id[BODY_LENGTH];
}

/** Human form XXX-XXX-XXX. */
export function formatId(id: string): string {
  return `${id.slice(0, 3)}-${id.slice(3, 6)}-${id.slice(6, 9)}`;
}

/**
 * Random id body with rejection sampling (31 * 8 = 248, so bytes >= 248 are discarded and every
 * symbol is equally likely), followed by the check character.
 */
export function generateId(random: RandomBytes): string {
  let body = '';
  while (body.length < BODY_LENGTH) {
    const bytes = random(16);
    for (let i = 0; i < bytes.length && body.length < BODY_LENGTH; i++) {
      const b = bytes[i]!;
      if (b < 248) body += ID_ALPHABET[b % 31]!;
    }
  }
  return body + checkChar(body);
}
