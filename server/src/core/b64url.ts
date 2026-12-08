// Base64url without padding (RFC 4648 section 5), strict: only canonical encodings are accepted.

const ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
const LOOKUP: Int16Array = (() => {
  const t = new Int16Array(128).fill(-1);
  for (let i = 0; i < ALPHABET.length; i++) t[ALPHABET.charCodeAt(i)] = i;
  return t;
})();

export function b64urlEncode(bytes: Uint8Array): string {
  let out = '';
  let i = 0;
  for (; i + 2 < bytes.length; i += 3) {
    const n = (bytes[i]! << 16) | (bytes[i + 1]! << 8) | bytes[i + 2]!;
    out += ALPHABET[(n >> 18) & 63]! + ALPHABET[(n >> 12) & 63]! + ALPHABET[(n >> 6) & 63]! + ALPHABET[n & 63]!;
  }
  const rest = bytes.length - i;
  if (rest === 1) {
    const n = bytes[i]! << 16;
    out += ALPHABET[(n >> 18) & 63]! + ALPHABET[(n >> 12) & 63]!;
  } else if (rest === 2) {
    const n = (bytes[i]! << 16) | (bytes[i + 1]! << 8);
    out += ALPHABET[(n >> 18) & 63]! + ALPHABET[(n >> 12) & 63]! + ALPHABET[(n >> 6) & 63]!;
  }
  return out;
}

/** Decodes canonical unpadded base64url; returns undefined for anything else. */
export function b64urlDecode(s: string): Uint8Array | undefined {
  if (typeof s !== 'string' || s.length % 4 === 1) return undefined;
  const outLen = Math.floor((s.length * 3) / 4);
  const out = new Uint8Array(outLen);
  let acc = 0;
  let bits = 0;
  let o = 0;
  for (let i = 0; i < s.length; i++) {
    const c = s.charCodeAt(i);
    const v = c < 128 ? LOOKUP[c]! : -1;
    if (v < 0) return undefined;
    acc = (acc << 6) | v;
    bits += 6;
    if (bits >= 8) {
      bits -= 8;
      out[o++] = (acc >> bits) & 0xff;
    }
    acc &= (1 << bits) - 1;
  }
  // Non-zero leftover bits mean a non-canonical encoding.
  if (acc !== 0) return undefined;
  return out;
}

/** Length in characters of the unpadded base64url encoding of n bytes. */
export function b64urlLength(n: number): number {
  return Math.ceil((n * 4) / 3);
}

/** True if s is a canonical base64url string encoding exactly n bytes. */
export function isB64urlOfLength(s: unknown, n: number): s is string {
  if (typeof s !== 'string' || s.length !== b64urlLength(n)) return false;
  const d = b64urlDecode(s);
  return d !== undefined && d.length === n;
}

/** True if s is a non-empty canonical base64url string. */
export function isB64url(s: unknown): s is string {
  if (typeof s !== 'string' || s.length === 0) return false;
  return b64urlDecode(s) !== undefined;
}
