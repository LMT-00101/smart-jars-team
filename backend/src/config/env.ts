import { z } from 'zod';

const optionalString = z
  .string()
  .optional()
  .transform((value) => (value && value.trim() !== '' ? value : undefined));

const envSchema = z.object({
  PORT: z.coerce.number().int().positive().default(3000),
  FIREBASE_CREDENTIALS_JSON: optionalString,
  GOOGLE_APPLICATION_CREDENTIALS: optionalString,
  GEMINI_API_KEY: optionalString,
  /** Optional override of the receipt model (default: RECEIPT_MODEL in services/receipt_ai.ts). */
  GEMINI_MODEL: optionalString,
  FIRESTORE_EMULATOR_HOST: optionalString,
  FIREBASE_AUTH_EMULATOR_HOST: optionalString,
  GCLOUD_PROJECT: optionalString,
});

export type Env = z.infer<typeof envSchema>;

export const env: Env = envSchema.parse(process.env);
