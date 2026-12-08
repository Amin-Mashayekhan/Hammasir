import { existsSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, expect, it } from 'vitest';
import { b64urlDecode } from '../src/core/b64url';
import { signedBytes, verifyEd25519 } from '../src/core/ed25519';
import type { RandomBytes } from '../src/core/types';
import { seededRandom, World } from './helpers';

const VECTORS = join(dirname(fileURLToPath(import.meta.url)), '..', '..', 'protocol', 'vectors', 'signing.json');
const haveVectors = existsSync(VECTORS);

interface SigningVectors {
  signPub: string;
  encPub: string;
  userId: string;
  nonce: string;
  register: { signedText: string; sig: string };
  auth: { signedText: string; sig: string };
}

/** Random source whose first 32-byte draw is the vector nonce, so `hello.nonce` equals it. */
function nonceFirst(nonce: string): RandomBytes {
  const rest = seededRandom(11);
  let used = false;
  return (n) => {
    if (!used && n === 32) {
      used = true;
      return b64urlDecode(nonce)!;
    }
    return rest(n);
  };
}

/** Every single-character change of `text` at a spread of positions (start, separators, end). */
function oneCharChanges(text: string): string[] {
  const positions = new Set([0, 1, text.indexOf('\n'), text.indexOf('\n') + 1, Math.floor(text.length / 2), text.length - 1]);
  const out: string[] = [];
  for (const i of positions) {
    const c = text[i]!;
    const repl = c === 'A' ? 'B' : 'A';
    out.push(text.slice(0, i) + repl + text.slice(i + 1));
  }
  return out;
}

describe.skipIf(!haveVectors)(
  `protocol vectors signing.json${haveVectors ? '' : ' (SKIPPED: ../protocol/vectors/signing.json not present)'}`,
  () => {
    const v = haveVectors ? (JSON.parse(readFileSync(VECTORS, 'utf8')) as SigningVectors) : undefined!;

    it('the server builds exactly the signed texts of the vectors', () => {
      const dec = new TextDecoder();
      expect(dec.decode(signedBytes('hammasir-v1-register', v.nonce, v.signPub, v.encPub))).toBe(v.register.signedText);
      expect(dec.decode(signedBytes('hammasir-v1-auth', v.nonce, v.userId))).toBe(v.auth.signedText);
    });

    it('the vector signatures verify over exactly those texts and fail after any one-character change', async () => {
      const pub = b64urlDecode(v.signPub)!;
      for (const { signedText, sig } of [v.register, v.auth]) {
        const s = b64urlDecode(sig)!;
        expect(await verifyEd25519(pub, s, new TextEncoder().encode(signedText))).toBe(true);
        for (const changed of oneCharChanges(signedText)) {
          expect(await verifyEd25519(pub, s, new TextEncoder().encode(changed)), JSON.stringify(changed)).toBe(false);
        }
      }
    });

    it('register with the vector values is accepted when hello carried the vector nonce', async () => {
      const w = new World({ random: nonceFirst(v.nonce) });
      const c = w.open();
      expect(c.nonce).toBe(v.nonce);
      const r = await c.request('register', { signPub: v.signPub, encPub: v.encPub, sig: v.register.sig });
      expect(r).toMatchObject({ t: 'ok', re: 1 });
    });

    it('register is refused when one character of the signed text differs (encPub changed)', async () => {
      const w = new World({ random: nonceFirst(v.nonce) });
      const c = w.open();
      const last = v.encPub.at(-2) === 'A' ? 'B' : 'A';
      const encPub = v.encPub.slice(0, -2) + last + v.encPub.slice(-1);
      expect(b64urlDecode(encPub)?.length).toBe(32);
      const r = await c.request('register', { signPub: v.signPub, encPub, sig: v.register.sig });
      expect(r).toEqual({ v: 1, t: 'err', re: 1, code: 'bad_signature' });
    });

    it('register is refused under another nonce', async () => {
      const w = new World();
      const c = w.open();
      expect(c.nonce).not.toBe(v.nonce);
      const r = await c.request('register', { signPub: v.signPub, encPub: v.encPub, sig: v.register.sig });
      expect(r).toMatchObject({ t: 'err', code: 'bad_signature' });
    });

    it('auth with the vector values is accepted, and refused under another nonce', async () => {
      const w = new World({ random: nonceFirst(v.nonce) });
      w.store.insertUser({ id: v.userId, signPub: v.signPub, encPub: v.encPub, createdAt: 0, lastSeenAt: 0 });
      const c = w.open();
      expect(c.nonce).toBe(v.nonce);
      expect(await c.request('auth', { userId: v.userId, sig: v.auth.sig })).toEqual({
        v: 1,
        t: 'ok',
        re: 1,
        userId: v.userId,
      });
      const other = w.open(); // a different nonce: the same signature no longer matches
      expect(await other.request('auth', { userId: v.userId, sig: v.auth.sig })).toMatchObject({
        t: 'err',
        code: 'unknown_user',
      });
    });
  },
);
