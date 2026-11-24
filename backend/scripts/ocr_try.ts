/**
 * DEV ONLY. Tries the real Gemini receipt reader on a local photo, without the server, a token or
 * Firestore (nothing is written anywhere). Uses up one request of the Gemini quota per run, and does not
 * go through the per-user scan limits of POST /receipts/scan.
 *
 * Usage (GEMINI_API_KEY, optional GEMINI_MODEL from backend/.env):
 *   npm run ocr:try -- <path to a .jpg/.jpeg/.png receipt photo>
 * Prints the ReceiptDraft (as POST /receipts/scan would return it) or the OCR error code
 * (quota | unavailable | timeout | unreadable). The image itself is never printed.
 *
 * Privacy: on the free tier Google may use what is sent to improve its products — use sample receipts.
 */
import '../src/config/load_env_file';
import { readFile } from 'node:fs/promises';
import { basename, extname } from 'node:path';
import { env } from '../src/config/env';
import { AppError } from '../src/errors';
import { GeminiReceiptOcr, OcrError, RECEIPT_MODEL, type ReceiptImageType } from '../src/services/receipt_ai';
import { decodeImage, MAX_SCAN_IMAGE_BYTES } from '../src/services/receipt_service';

const MIME_BY_EXTENSION: Record<string, ReceiptImageType> = {
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
};

async function main(): Promise<void> {
  const [path] = process.argv.slice(2);
  const mimeType = path ? MIME_BY_EXTENSION[extname(path).toLowerCase()] : undefined;
  if (!path || !mimeType) {
    console.error('Usage: npm run ocr:try -- <receipt photo .jpg/.jpeg/.png>');
    process.exitCode = 1;
    return;
  }
  if (!env.GEMINI_API_KEY) {
    console.error('GEMINI_API_KEY is not set (put it in backend/.env).');
    process.exitCode = 1;
    return;
  }

  let bytes: Buffer;
  try {
    bytes = await readFile(path);
  } catch {
    console.error(`Cannot read ${path}`);
    process.exitCode = 1;
    return;
  }
  // Same checks as the scan endpoint (size, real JPEG/PNG signature).
  let data: Buffer;
  try {
    data = decodeImage(bytes.toString('base64'), mimeType, MAX_SCAN_IMAGE_BYTES);
  } catch (err) {
    console.error(`Image refused: ${err instanceof AppError ? `${err.code} (${err.message})` : 'invalid image'}`);
    process.exitCode = 1;
    return;
  }

  const model = env.GEMINI_MODEL ?? RECEIPT_MODEL;
  console.log(`DEV ONLY — reading ${basename(path)} (${Math.round(data.length / 1024)} KB, ${mimeType}) with ${model}…`);
  const started = Date.now();
  try {
    const draft = await new GeminiReceiptOcr(env.GEMINI_API_KEY, model).extract({ data, mimeType });
    console.log(`OK in ${Date.now() - started} ms:`);
    console.log(JSON.stringify(draft, null, 2));
  } catch (err) {
    const reason = err instanceof OcrError ? err.reason : 'unavailable';
    console.error(`OCR error: ${reason} (after ${Date.now() - started} ms)`);
    process.exitCode = 2;
  }
}

void main();
