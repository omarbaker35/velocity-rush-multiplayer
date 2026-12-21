/** An error that is safe to show to the client. Anything else becomes a generic 500. */
export class HttpError extends Error {
  status: number;
  code: string;
  headers: Record<string, string>;
  constructor(status: number, code: string, message: string, headers: Record<string, string> = {}) {
    super(message);
    this.status = status;
    this.code = code;
    this.headers = headers;
  }
}

export const badRequest = (msg: string, code = "bad_request") => new HttpError(400, code, msg);
export const unauthorized = (msg = "Authentication required.") => new HttpError(401, "unauthorized", msg);
export const forbidden = (msg = "Not allowed.") => new HttpError(403, "forbidden", msg);
export const notFound = (msg = "Not found.") => new HttpError(404, "not_found", msg);
export const conflict = (msg: string, code = "conflict") => new HttpError(409, code, msg);
export const tooMany = (msg: string, retryAfterSec: number) =>
  new HttpError(429, "rate_limited", msg, { "Retry-After": String(Math.max(1, Math.ceil(retryAfterSec))) });
export const unavailable = (msg: string, code = "unavailable") => new HttpError(503, code, msg);
