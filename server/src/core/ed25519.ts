// Ed25519 signature verification with WebCrypto. `crypto.subtle` with the standard algorithm name
// "Ed25519" exists in Cloudflare Workers and in Node 22, so the same code runs on both hosts.

export type Verify = (publicKey: Uint8Array, signature: Uint8Array, message: Uint8Array) => Promise<boolean>;

/** Copies into a fresh ArrayBuffer-backed view (WebCrypto typings reject SharedArrayBuffer views). */
function own(bytes: Uint8Array): Uint8Array<ArrayBuffer> {
  const out = new Uint8Array(new ArrayBuffer(bytes.length));
  out.set(bytes);
  return out;
}

export const verifyEd25519: Verify = async (publicKey, signature, message) => {
  if (publicKey.length !== 32 || signature.length !== 64) return false;
  try {
    const key = await crypto.subtle.importKey('raw', own(publicKey), { name: 'Ed25519' }, false, ['verify']);
    return await crypto.subtle.verify({ name: 'Ed25519' }, key, own(signature), own(message));
  } catch {
    // Invalid point encodings and the like are a failed verification, never an exception for the caller.
    return false;
  }
};

const encoder = new TextEncoder();

/** UTF-8 of the strings joined with "\n" (spec 3 and 5). */
export function signedBytes(...parts: string[]): Uint8Array {
  return encoder.encode(parts.join('\n'));
}
