/**
 * Drives a callable the way Cloud Run drives it: a real HTTP POST into the
 * exported handler, mounted on a real Express app with a real JSON body parser.
 *
 * This is the only harness that exercises the parts of the callable contract
 * that live OUTSIDE our handler body — App Check enforcement, ID-token
 * verification, and the HttpsError-to-HTTP mapping. `wrap()` skips all three,
 * which is precisely why `enforceAppCheck: true` at App Check rollout stage 0
 * could not be caught by a unit test.
 */
import express from 'express';
import { createServer } from 'node:http';
import type { AddressInfo } from 'node:net';

/**
 * The shape the exported callables actually satisfy. Typed structurally rather
 * than imported, because firebase-functions carries its own copy of the Express
 * types and the two nominal types do not unify.
 */
type MountedHandler = (
  req: express.Request,
  res: express.Response,
) => void | Promise<void>;

export interface CallOptions {
  data?: unknown;
  /** A genuine Auth-emulator ID token. Omit to call as an anonymous client. */
  idToken?: string;
  /** An App Check token. Our app sends none at rollout stage 0. */
  appCheckToken?: string;
  headers?: Record<string, string>;
}

export interface CallResponse {
  status: number;
  /** The `result` half of the callable protocol envelope, on success. */
  result: unknown;
  /** The canonical error code, e.g. `UNAUTHENTICATED`. */
  errorStatus?: string;
  /** The error message — our own code, e.g. `sign_in_required`. */
  errorMessage?: string;
  raw: unknown;
}

export async function callOverHttp(
  fn: unknown,
  opts: CallOptions = {},
): Promise<CallResponse> {
  const handler = fn as MountedHandler;
  const app = express();
  app.use(express.json());
  app.post('/', (req, res) => {
    void handler(req, res);
  });

  const server = createServer(app);
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  try {
    const { port } = server.address() as AddressInfo;
    const headers: Record<string, string> = {
      'Content-Type': 'application/json',
      ...opts.headers,
    };
    if (opts.idToken) headers.Authorization = `Bearer ${opts.idToken}`;
    if (opts.appCheckToken) headers['X-Firebase-AppCheck'] = opts.appCheckToken;

    const res = await fetch(`http://127.0.0.1:${port}/`, {
      method: 'POST',
      headers,
      body: JSON.stringify({ data: opts.data ?? {} }),
    });
    const text = await res.text();
    const raw: unknown = text.length > 0 ? JSON.parse(text) : null;
    const envelope = (raw ?? {}) as {
      result?: unknown;
      error?: { status?: string; message?: string };
    };
    return {
      status: res.status,
      result: envelope.result,
      errorStatus: envelope.error?.status,
      errorMessage: envelope.error?.message,
      raw,
    };
  } finally {
    await new Promise<void>((resolve) => server.close(() => resolve()));
  }
}

/**
 * The message the FRAMEWORK produces when it rejects a request before our
 * handler ever runs — a failed App Check or a rejected ID token. Our own
 * refusals carry snake_case machine codes (`sign_in_required`,
 * `admin_required`), so the two are always distinguishable.
 */
export const FRAMEWORK_REJECTION = 'Unauthenticated';
