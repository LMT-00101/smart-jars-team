import { Timestamp } from 'firebase-admin/firestore';

/** Firestore Timestamp → ISO 8601 string (null when missing). */
export function toIso(value: unknown): string | null {
  return value instanceof Timestamp ? value.toDate().toISOString() : null;
}
