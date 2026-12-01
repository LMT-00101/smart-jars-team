/**
 * Hand-written OpenAPI 3 document served at /docs (Swagger UI) and /docs.json.
 * Keep in sync with src/routes when adding or changing endpoints.
 */
import { BANK_TX_LIMIT } from '../services/bank_gateway';
import { EXPENSE_CATEGORIES } from '../services/expense_service';
import { JAR_ICONS } from '../services/jar_service';
import { MAX_LINKED_BANKS } from '../services/linked_bank_service';
import { MAX_AMOUNT } from '../services/money';
import { MAX_SEARCH_SCAN } from '../services/transaction_query_service';
import {
  GENERIC_RESET_MESSAGE,
  RESET_MAX_PER_HOUR,
  RESET_RESEND_SECONDS,
} from '../services/password_reset_service';
import { TOPUP_AMOUNTS } from '../services/carriers';
import { REFUND_WINDOW_DAYS, REFUNDABLE_TYPES } from '../services/refund_service';
import { RECEIPT_MODEL } from '../services/receipt_ai';
import {
  MAX_SCAN_IMAGE_BYTES,
  MAX_STORED_IMAGE_BYTES,
  SCAN_DAILY_LIMIT,
  SCAN_MIN_INTERVAL_MS,
} from '../services/receipt_service';

const idParam = (description: string) => ({
  name: 'id',
  in: 'path',
  required: true,
  description,
  schema: { type: 'string', pattern: '^[A-Za-z0-9_-]{1,128}$' },
});

const jarIdParam = {
  name: 'id',
  in: 'path',
  required: true,
  schema: { type: 'string', pattern: '^[A-Za-z0-9_-]{1,128}$' },
};

const errorResponse =(description: string) => ({
  description,
  content: { 'application/json': { schema: { $ref: '#/components/schemas/Error' } } },
});

const json = (ref: string) => ({
  'application/json': { schema: { $ref: `#/components/schemas/${ref}` } },
});

export const openApiDocument = {
  openapi: '3.0.3',
  info: {
    title: 'Smart Jars API',
    version: '1.0.0',
    description:
      'REST API for the Smart Jars app. Money amounts are integers in VND (dong). ' +
      'All /api/v1 endpoints except /api/v1/auth/* need `Authorization: Bearer <Firebase ID token>`.\n\n' +
      'Sign-up flow: `POST /auth/otp/request` → `POST /auth/otp/verify` → create the Firebase account with the ' +
      'internal email `<phone>@smartjars.example.com` → `POST /users` with its ID token. ' +
      'The OTP is simulated: the mock SMS gateway returns the code as `demoCode`.',
  },
  servers: [{ url: '/' }],
  tags: [
    { name: 'System' },
    {
      name: 'Auth',
      description:
        'Phone verification by (simulated) OTP for sign-up, and forgotten password. No token needed. ' +
        'Every other endpoint checks token revocation: after a password reset, tokens issued before it answer ' +
        '401 `token_revoked`.',
    },
    { name: 'Users' },
    { name: 'Accounts' },
    {
      name: 'Jars',
      description:
        'Jars of the signed-in user. Money moves only through POST /jars/transfers (wallet ↔ jar, jar ↔ jar) ' +
        'and POST /expenses; each is one Firestore transaction that also writes a transaction and a notification.',
    },
    { name: 'Expenses' },
    {
      name: 'Plan',
      description:
        'Monthly plan (6-jar method): expected income + a whole percent per jar, total 100, repeating every ' +
        'month. A spending jar\'s limit = its planned amount (80% / 100% notifications, once per jar per month ' +
        'for each threshold); a savings jar is tracked as "saved this month". POST /plan/distribute splits money ' +
        'from the wallet into the jars.',
    },
    {
      name: 'Stats',
      description:
        'Charts data. Spending uses exactly the "Tổng chi" rule of the history screen, so the numbers match. ' +
        'Income = successful top-ups + money received from users (p2pIn). Months are cut at Vietnamese midnight.',
    },
    {
      name: 'Linked banks',
      description:
        'Cards / bank accounts linked to the user. Only the last 4 digits of the number are stored (`accountMasked`).',
    },
    {
      name: 'Top-ups & withdrawals',
      description:
        `Go through a simulated bank (MockBankGateway): it answers after 1–2 seconds and rejects amounts above ` +
        `${BANK_TX_LIMIT} đ per transaction. A rejection is still recorded: the response is 201 with ` +
        '`status: "failed"` and `failureReason: "bank_limit_exceeded"`, and no balance changes.',
    },
    {
      name: 'Transactions',
      description:
        'History by month (Vietnam time, UTC+7). `totalSpent` sums successful `expense`, `p2pOut`, `bankTransfer` ' +
        'and `phoneTopup` transactions (not withdrawals to own cards, not jar transfers).',
    },
    {
      name: 'Transfers',
      description:
        'Send money to another Smart Jars user (account number = phone) or to a bank account. Source: the wallet, ' +
        'a savings jar or a linked card. When a bank is involved (card source or bank target) it is asked before ' +
        `the Firestore transaction; above ${BANK_TX_LIMIT} đ the result is 201 with \`status: "failed"\`. ` +
        'Wallet/jar → user is internal (no bank, no limit).',
    },
    {
      name: 'Notifications',
      description: 'Written with every transaction. The app polls GET /notifications every 15 seconds.',
    },
    {
      name: 'Phone top-ups',
      description:
        `Simulated carriers (PhoneTopupGateway). Amounts: ${TOPUP_AMOUNTS.join(', ')} đ. The carrier is found from ` +
        'the number prefix (Viettel, Vinaphone, MobiFone, Vietnamobile, Gmobile). The demo carrier refuses numbers ' +
        'ending in `0000`: 201 with `status: "failed"`, `failureReason: "carrier_rejected"`, no money moves.',
    },
    {
      name: 'Receipts',
      description:
        `Scan reads a receipt photo with Gemini (\`${RECEIPT_MODEL}\`, free tier: Google may use the images to ` +
        'improve its products — demo with sample receipts) and writes nothing. Limits per user: one scan every ' +
        `${SCAN_MIN_INTERVAL_MS / 1000} s and ${SCAN_DAILY_LIMIT} per day (429 \`ocr_rate_limited\` + Retry-After). ` +
        'Saving (POST /receipts) is one Firestore transaction: jar debited, `expense` transaction with `order`, ' +
        'notification and receipt. An old receipt is dated on its purchase day but debits the jar now.',
    },
  ],
  components: {
    securitySchemes: {
      bearerAuth: { type: 'http', scheme: 'bearer', bearerFormat: 'Firebase ID token' },
    },
    schemas: {
      Error: {
        type: 'object',
        required: ['error', 'message'],
        properties: {
          error: { type: 'string', example: 'validation_error' },
          message: { type: 'string', example: 'phone: Phone must be 10 digits starting with 0' },
        },
      },
      Health: {
        type: 'object',
        properties: {
          status: { type: 'string', example: 'ok' },
          time: { type: 'string', format: 'date-time' },
        },
      },
      OtpRequest: {
        type: 'object',
        required: ['phone'],
        additionalProperties: false,
        properties: {
          phone: { type: 'string', pattern: '^0\\d{9}$', example: '0912345678' },
        },
      },
      OtpChallenge: {
        type: 'object',
        properties: {
          expiresInSeconds: { type: 'integer', example: 300 },
          resendAfterSeconds: { type: 'integer', example: 30 },
          demoCode: {
            type: 'string',
            example: '042917',
            description: 'Only with the mock SMS gateway (demo). A real SMS gateway never returns the code.',
          },
        },
      },
      OtpVerify: {
        type: 'object',
        required: ['phone', 'code'],
        additionalProperties: false,
        properties: {
          phone: { type: 'string', pattern: '^0\\d{9}$', example: '0912345678' },
          code: { type: 'string', pattern: '^\\d{6}$', example: '042917' },
        },
      },
      OtpVerified: {
        type: 'object',
        properties: {
          verified: { type: 'boolean', example: true },
          verifiedUntil: {
            type: 'string',
            format: 'date-time',
            description: 'POST /users must be called before this time (10 minutes).',
          },
        },
      },
      CreateUser: {
        type: 'object',
        required: ['displayName', 'phone', 'email'],
        additionalProperties: false,
        properties: {
          displayName: { type: 'string', minLength: 1, maxLength: 50, example: 'Nguyễn Văn A' },
          phone: { type: 'string', pattern: '^0\\d{9}$', example: '0912345678' },
          email: {
            type: 'string',
            format: 'email',
            example: 'a@gmail.com',
            description: 'Real email, stored as profile info only (sign-in uses the phone number).',
          },
        },
      },
      UpdateUser: {
        type: 'object',
        additionalProperties: false,
        description: 'At least one field is required.',
        properties: {
          displayName: { type: 'string', minLength: 1, maxLength: 50 },
          avatarBase64: {
            type: 'string',
            nullable: true,
            maxLength: 700000,
            description: 'JPEG as base64 (256 px). null removes the avatar.',
          },
        },
      },
      User: {
        type: 'object',
        properties: {
          uid: { type: 'string' },
          displayName: { type: 'string' },
          email: { type: 'string', nullable: true, description: 'Real email (profile info)' },
          phone: { type: 'string' },
          accountNo: { type: 'string', description: 'Same as phone' },
          avatarBase64: { type: 'string', nullable: true },
          walletBalance: { type: 'integer', example: 0 },
          createdAt: { type: 'string', format: 'date-time', nullable: true },
        },
      },
      Account: {
        type: 'object',
        properties: {
          accountNo: { type: 'string', example: '0912345678' },
          displayName: { type: 'string', example: 'Nguyễn Văn A' },
        },
      },
      Jar: {
        type: 'object',
        properties: {
          id: { type: 'string', example: 'Xk3pQ9vT1aBcDeFgHiJk' },
          name: { type: 'string', example: 'Du lịch' },
          icon: { type: 'string', enum: [...JAR_ICONS], example: 'travel' },
          color: { type: 'string', example: '#0277BD' },
          balance: { type: 'integer', example: 200000 },
          isSavings: { type: 'boolean', example: true },
          order: { type: 'integer', example: 2 },
          createdAt: { type: 'string', format: 'date-time', nullable: true },
        },
      },
      CreateJar: {
        type: 'object',
        required: ['name', 'icon', 'color'],
        additionalProperties: false,
        properties: {
          name: { type: 'string', minLength: 1, maxLength: 30, example: 'Quà tặng' },
          icon: { type: 'string', enum: [...JAR_ICONS], example: 'gift' },
          color: { type: 'string', pattern: '^#[0-9A-Fa-f]{6}$', example: '#FF8800' },
          isSavings: { type: 'boolean', default: false },
        },
      },
      UpdateJar: {
        type: 'object',
        additionalProperties: false,
        description: 'At least one field.',
        properties: {
          name: { type: 'string', minLength: 1, maxLength: 30, example: 'Sắm Tết' },
          icon: { type: 'string', enum: [...JAR_ICONS] },
          color: { type: 'string', pattern: '^#[0-9A-Fa-f]{6}$' },
          isSavings: { type: 'boolean' },
        },
      },
      TransferEndpoint: {
        type: 'object',
        required: ['kind'],
        additionalProperties: false,
        description: '`{ "kind": "wallet" }` or `{ "kind": "jar", "id": "<jarId>" }`.',
        properties: {
          kind: { type: 'string', enum: ['wallet', 'jar'] },
          id: { type: 'string', description: 'Jar id (required when kind = jar)' },
        },
      },
      JarTransfer: {
        type: 'object',
        required: ['from', 'to', 'amount'],
        additionalProperties: false,
        properties: {
          from: { $ref: '#/components/schemas/TransferEndpoint' },
          to: { $ref: '#/components/schemas/TransferEndpoint' },
          amount: { type: 'integer', minimum: 1, maximum: MAX_AMOUNT, example: 200000 },
          note: { type: 'string', maxLength: 200, example: 'Để dành đi Đà Lạt' },
        },
        example: { from: { kind: 'wallet' }, to: { kind: 'jar', id: '<jarId>' }, amount: 200000 },
      },
      CreateExpense: {
        type: 'object',
        required: ['jarId', 'amount', 'category'],
        additionalProperties: false,
        properties: {
          jarId: { type: 'string', example: '<jarId>' },
          amount: { type: 'integer', minimum: 1, maximum: MAX_AMOUNT, example: 45000 },
          category: { type: 'string', enum: [...EXPENSE_CATEGORIES], example: 'food' },
          note: { type: 'string', maxLength: 200, example: 'Phở bò' },
          spentAt: {
            type: 'string',
            format: 'date-time',
            description: 'When the money was spent (default now; not in the future). Becomes the transaction date.',
            example: '2026-11-21T12:30:00+07:00',
          },
        },
      },
      TxParty: {
        type: 'object',
        properties: {
          kind: { type: 'string', example: 'jar', description: 'wallet | jar | merchant | bank | user' },
          id: { type: 'string', nullable: true },
          label: { type: 'string', example: 'Du lịch' },
        },
      },
      Transaction: {
        type: 'object',
        properties: {
          id: { type: 'string' },
          code: { type: 'string', example: 'SJ261121K7Q2ZD', description: 'SJ + yyMMdd (Vietnam date) + 6 chars' },
          type: {
            type: 'string',
            enum: ['topup', 'withdraw', 'jarTransfer', 'expense', 'p2pOut', 'p2pIn', 'bankTransfer', 'phoneTopup'],
          },
          title: { type: 'string', example: 'Chuyển từ Ví sang hũ Du lịch' },
          amount: { type: 'integer', example: 200000 },
          direction: { type: 'string', enum: ['in', 'out', 'internal'] },
          status: { type: 'string', enum: ['success', 'failed', 'refundRequested'] },
          createdAt: { type: 'string', format: 'date-time', nullable: true },
          source: { $ref: '#/components/schemas/TxParty' },
          target: { $ref: '#/components/schemas/TxParty' },
          category: { type: 'string', nullable: true, example: null },
          note: { type: 'string', nullable: true },
          receiptId: { type: 'string', nullable: true },
          failureReason: {
            type: 'string',
            nullable: true,
            example: null,
            description: 'Set when status = failed, e.g. `bank_limit_exceeded`.',
          },
          order: {
            nullable: true,
            allOf: [{ $ref: '#/components/schemas/TxOrder' }],
            description: 'Purchase details; set for expenses saved from a receipt and phone top-ups, else null.',
          },
          refundRequestedAt: {
            type: 'string',
            format: 'date-time',
            nullable: true,
            example: null,
            description: 'Set when status = refundRequested.',
          },
          refundReason: { type: 'string', nullable: true, example: null },
        },
      },
      TxOrder: {
        type: 'object',
        properties: {
          originalPrice: { type: 'integer', example: 105000 },
          discount: { type: 'integer', example: 10000 },
          service: { type: 'string', nullable: true, example: 'Ăn uống' },
          orderCode: { type: 'string', nullable: true, example: null },
          description: { type: 'string', nullable: true, example: 'Phin Sữa Đá x2, Bánh mì que x1' },
        },
      },
      ReceiptItem: {
        type: 'object',
        required: ['name', 'qty', 'amount'],
        properties: {
          name: { type: 'string', maxLength: 100, example: 'Phin Sữa Đá' },
          qty: { type: 'integer', minimum: 1, example: 2 },
          unitPrice: { type: 'integer', nullable: true, example: 35000 },
          amount: { type: 'integer', minimum: 0, example: 70000 },
        },
      },
      ScanReceipt: {
        type: 'object',
        required: ['imageBase64', 'mimeType'],
        additionalProperties: false,
        properties: {
          imageBase64: {
            type: 'string',
            description: `JPEG or PNG bytes in base64, at most ${MAX_SCAN_IMAGE_BYTES / 1024 / 1024} MB decoded (body ≤ 6 MB).`,
          },
          mimeType: { type: 'string', enum: ['image/jpeg', 'image/png'] },
        },
      },
      ReceiptDraft: {
        type: 'object',
        description: 'Read from the photo; every field may be wrong or missing — the user reviews it before saving.',
        properties: {
          merchant: { type: 'string', nullable: true, example: 'Highlands Coffee' },
          purchasedAt: { type: 'string', format: 'date', nullable: true, example: '2026-11-20' },
          total: { type: 'integer', nullable: true, example: 95000 },
          subtotal: { type: 'integer', nullable: true, example: 105000 },
          discount: { type: 'integer', nullable: true, example: 10000 },
          items: { type: 'array', items: { $ref: '#/components/schemas/ReceiptItem' } },
          category: { type: 'string', enum: EXPENSE_CATEGORIES, example: 'food' },
          rawText: { type: 'string' },
          ocrSource: { type: 'string', enum: ['gemini'] },
        },
      },
      CreateReceipt: {
        type: 'object',
        required: ['jarId', 'merchant', 'purchasedAt', 'total', 'category', 'ocrSource'],
        additionalProperties: false,
        properties: {
          jarId: { type: 'string', example: '<jarId>' },
          merchant: { type: 'string', minLength: 1, maxLength: 100, example: 'Highlands Coffee' },
          purchasedAt: { type: 'string', format: 'date', example: '2026-11-20', description: 'Not in the future' },
          total: { type: 'integer', minimum: 1, maximum: MAX_AMOUNT, example: 95000 },
          subtotal: { type: 'integer', minimum: 1, example: 105000 },
          discount: { type: 'integer', minimum: 0, example: 10000, description: '≤ subtotal' },
          items: { type: 'array', maxItems: 50, items: { $ref: '#/components/schemas/ReceiptItem' } },
          category: { type: 'string', enum: EXPENSE_CATEGORIES, example: 'food' },
          note: { type: 'string', maxLength: 200 },
          imageBase64: {
            type: 'string',
            description: `JPEG (≤ 600 px, compressed by the app), at most ${MAX_STORED_IMAGE_BYTES / 1024} KB decoded`,
          },
          ocrSource: { type: 'string', enum: ['gemini', 'mlkit', 'manual'] },
          rawText: { type: 'string', maxLength: 5000 },
        },
      },
      ReceiptSummary: {
        type: 'object',
        properties: {
          id: { type: 'string' },
          merchant: { type: 'string' },
          purchasedAt: { type: 'string', format: 'date' },
          total: { type: 'integer' },
          subtotal: { type: 'integer', nullable: true },
          discount: { type: 'integer', nullable: true },
          items: { type: 'array', items: { $ref: '#/components/schemas/ReceiptItem' } },
          category: { type: 'string', enum: EXPENSE_CATEGORIES },
          jarId: { type: 'string' },
          txId: { type: 'string' },
          ocrSource: { type: 'string', enum: ['gemini', 'mlkit', 'manual'] },
          note: { type: 'string', nullable: true },
          hasImage: { type: 'boolean' },
          createdAt: { type: 'string', format: 'date-time', nullable: true },
        },
      },
      Receipt: {
        allOf: [
          { $ref: '#/components/schemas/ReceiptSummary' },
          {
            type: 'object',
            properties: {
              imageBase64: { type: 'string', nullable: true },
              rawText: { type: 'string', nullable: true },
            },
          },
        ],
      },
      ReceiptList: {
        type: 'object',
        properties: {
          month: { type: 'string', example: '2026-11' },
          total: { type: 'integer', example: 350000, description: 'Whole month, all categories' },
          byCategory: {
            type: 'object',
            additionalProperties: { type: 'integer' },
            example: { food: 150000, shopping: 200000, transport: 0 },
          },
          items: {
            type: 'array',
            description: 'Newest first, filtered by category; without image and raw text',
            items: { $ref: '#/components/schemas/ReceiptSummary' },
          },
        },
      },
      LinkedBank: {
        type: 'object',
        properties: {
          id: { type: 'string', example: '9f917aee322773b948c7' },
          bankBin: { type: 'string', example: '970436' },
          bankShortName: { type: 'string', example: 'Vietcombank' },
          logo: { type: 'string', nullable: true, example: 'https://api.vietqr.io/img/VCB.png' },
          accountMasked: { type: 'string', example: '****6789' },
          holderName: { type: 'string', example: 'NGUYEN VAN A' },
          createdAt: { type: 'string', format: 'date-time', nullable: true },
        },
      },
      CreateLinkedBank: {
        type: 'object',
        required: ['bankBin', 'bankShortName', 'accountNumber', 'holderName'],
        additionalProperties: false,
        properties: {
          bankBin: { type: 'string', pattern: '^\\d{6}$', example: '970436', description: 'VietQR BIN' },
          bankShortName: { type: 'string', minLength: 1, maxLength: 50, example: 'Vietcombank' },
          logo: { type: 'string', format: 'uri', description: 'https only', example: 'https://api.vietqr.io/img/VCB.png' },
          accountNumber: {
            type: 'string',
            pattern: '^\\d{6,19}$',
            example: '0123456789',
            description: 'Full number; only the last 4 digits are stored.',
          },
          holderName: { type: 'string', minLength: 1, maxLength: 50, example: 'Nguyen Van A', description: 'Stored in upper case' },
        },
      },
      Topup: {
        type: 'object',
        required: ['linkedBankId', 'to', 'amount'],
        additionalProperties: false,
        properties: {
          linkedBankId: { type: 'string', example: '<linkedBankId>' },
          to: { $ref: '#/components/schemas/TransferEndpoint' },
          amount: { type: 'integer', minimum: 1, maximum: MAX_AMOUNT, example: 500000 },
          note: { type: 'string', maxLength: 200 },
        },
        example: { linkedBankId: '<linkedBankId>', to: { kind: 'wallet' }, amount: 500000 },
      },
      Withdrawal: {
        type: 'object',
        required: ['from', 'linkedBankId', 'amount'],
        additionalProperties: false,
        description: '`from` is the wallet or a savings jar (`isSavings: true`).',
        properties: {
          from: { $ref: '#/components/schemas/TransferEndpoint' },
          linkedBankId: { type: 'string', example: '<linkedBankId>' },
          amount: { type: 'integer', minimum: 1, maximum: MAX_AMOUNT, example: 100000 },
          note: { type: 'string', maxLength: 200 },
        },
        example: { from: { kind: 'wallet' }, linkedBankId: '<linkedBankId>', amount: 100000 },
      },
      TransferSource: {
        type: 'object',
        required: ['kind'],
        description:
          '`{kind:"wallet"}`, `{kind:"jar", id}` (savings jar only) or `{kind:"bank", linkedBankId}` (linked card).',
        properties: {
          kind: { type: 'string', enum: ['wallet', 'jar', 'bank'] },
          id: { type: 'string', description: 'Jar id (kind = jar)' },
          linkedBankId: { type: 'string', description: 'Linked card id (kind = bank)' },
        },
      },
      TransferTarget: {
        type: 'object',
        required: ['kind'],
        description:
          '`{kind:"user", accountNo}` (another Smart Jars user; account number = phone) or ' +
          '`{kind:"bank", bankBin, bankShortName, accountNumber, holderName}` (only the last 4 digits are kept).',
        properties: {
          kind: { type: 'string', enum: ['user', 'bank'] },
          accountNo: { type: 'string', pattern: '^0\\d{9}$', example: '0987654321' },
          bankBin: { type: 'string', pattern: '^\\d{6}$', example: '970418' },
          bankShortName: { type: 'string', example: 'BIDV' },
          accountNumber: { type: 'string', pattern: '^\\d{6,19}$', example: '1234567890123' },
          holderName: { type: 'string', example: 'Tran Thi B' },
        },
      },
      Transfer: {
        type: 'object',
        required: ['from', 'to', 'amount'],
        additionalProperties: false,
        properties: {
          from: { $ref: '#/components/schemas/TransferSource' },
          to: { $ref: '#/components/schemas/TransferTarget' },
          amount: { type: 'integer', minimum: 1, maximum: MAX_AMOUNT, example: 200000 },
          note: { type: 'string', maxLength: 200 },
        },
        example: {
          from: { kind: 'wallet' },
          to: { kind: 'user', accountNo: '0987654321' },
          amount: 200000,
          note: 'Trả tiền ăn',
        },
      },
      Notification: {
        type: 'object',
        properties: {
          id: { type: 'string' },
          title: { type: 'string', example: 'Nhận tiền' },
          body: { type: 'string', example: 'Bạn nhận 200.000 đ từ Nguyễn Văn A (0912345678).' },
          read: { type: 'boolean' },
          createdAt: { type: 'string', format: 'date-time', nullable: true },
          txId: { type: 'string', nullable: true },
          type: {
            type: 'string',
            enum: ['transaction', 'budgetWarning', 'budgetExceeded'],
            description:
              '`budgetWarning` / `budgetExceeded`: a jar reached 80% / 100% of its monthly spending limit ' +
              '(sent once per jar per month for each threshold). Older notifications are `transaction`.',
          },
        },
      },
      PlanItem: {
        type: 'object',
        properties: {
          jarId: { type: 'string' },
          jarName: { type: 'string', example: 'Thiết yếu' },
          icon: { type: 'string', example: 'essentials' },
          color: { type: 'string', example: '#2E7D32' },
          isSavings: { type: 'boolean' },
          percent: { type: 'integer', minimum: 0, maximum: 100, example: 55 },
          amount: {
            type: 'integer',
            nullable: true,
            example: 5500000,
            description: 'floor(income × percent / 100); leftover dong go to the largest percent. null before a plan is saved.',
          },
        },
      },
      Plan: {
        type: 'object',
        properties: {
          exists: { type: 'boolean', description: 'false → defaults (55/10/10/10/10/5 by default jar), nothing saved' },
          income: { type: 'integer', nullable: true, example: 10000000 },
          percentTotal: { type: 'integer', example: 100, description: '< 100 after a jar was deleted' },
          items: { type: 'array', description: 'Every jar, in order (also those at 0%)', items: { $ref: '#/components/schemas/PlanItem' } },
        },
      },
      SavePlan: {
        type: 'object',
        required: ['income', 'percents'],
        additionalProperties: false,
        properties: {
          income: { type: 'integer', minimum: 1, maximum: MAX_AMOUNT, example: 10000000 },
          percents: {
            type: 'object',
            description: 'Whole percent 0–100 per jar id; jars left out are 0%. The values must add up to 100.',
            additionalProperties: { type: 'integer', minimum: 0, maximum: 100 },
            example: { jarIdThietYeu: 55, jarIdKhanCap: 10, jarIdDuLich: 10, jarIdMuaSam: 10, jarIdHocTap: 10, jarIdDauTu: 5 },
          },
        },
      },
      PlanProgressItem: {
        type: 'object',
        description: 'A jar with a percent > 0. Spending jars have used/remaining/usedPercent, savings jars saved/savedPercent.',
        properties: {
          jarId: { type: 'string' },
          jarName: { type: 'string' },
          icon: { type: 'string' },
          color: { type: 'string' },
          kind: { type: 'string', enum: ['spending', 'savings'] },
          percent: { type: 'integer' },
          planned: { type: 'integer', example: 5500000 },
          used: {
            type: 'integer',
            nullable: true,
            example: 4400000,
            description:
              'Spent from the jar in the month (successful or refund-requested expense, p2pOut, bankTransfer, ' +
              'phoneTopup; same rule as "Tổng chi").',
          },
          remaining: { type: 'integer', nullable: true, example: 1100000, description: 'planned − used; negative = over the plan' },
          usedPercent: { type: 'number', nullable: true, example: 80, description: 'used × 100 / planned, 1 decimal' },
          saved: {
            type: 'integer',
            nullable: true,
            description:
              'NET saved in the month: money in (jarTransfer / topup to the jar, plan distribution) minus money out ' +
              '(successful jarTransfer out — also sweeping —, withdraw, p2pOut, bankTransfer, expense, phoneTopup from the jar); never below 0.',
          },
          savedPercent: { type: 'number', nullable: true },
          status: {
            type: 'string',
            enum: ['none', 'ok', 'warning', 'exceeded'],
            description: 'Spending jars: ok < 80%, warning ≥ 80%, exceeded ≥ 100%. Savings jars: none (never warned).',
          },
        },
      },
      PlanProgress: {
        type: 'object',
        properties: {
          month: { type: 'string', example: '2026-11' },
          hasPlan: { type: 'boolean' },
          income: { type: 'integer', nullable: true },
          percentTotal: { type: 'integer' },
          totals: {
            type: 'object',
            properties: {
              spendingPlanned: { type: 'integer' },
              spendingUsed: { type: 'integer' },
              spendingRemaining: { type: 'integer' },
              savingsPlanned: { type: 'integer' },
              savingsSaved: { type: 'integer' },
            },
          },
          items: { type: 'array', items: { $ref: '#/components/schemas/PlanProgressItem' } },
        },
      },
      Distribute: {
        type: 'object',
        required: ['amount'],
        additionalProperties: false,
        properties: { amount: { type: 'integer', minimum: 1, maximum: MAX_AMOUNT, example: 10000000 } },
      },
      Distribution: {
        type: 'object',
        properties: {
          amount: { type: 'integer', example: 10000000 },
          transactions: {
            type: 'array',
            description: 'One internal jarTransfer (wallet → jar) per jar that receives money; not counted as spending.',
            items: { $ref: '#/components/schemas/Transaction' },
          },
          items: {
            type: 'array',
            items: {
              type: 'object',
              properties: { jarId: { type: 'string' }, jarName: { type: 'string' }, amount: { type: 'integer' } },
            },
          },
        },
      },
      MonthlyStats: {
        type: 'object',
        properties: {
          months: {
            type: 'array',
            description: 'Oldest first; the last one is the current month. Months without activity are 0.',
            items: {
              type: 'object',
              properties: {
                month: { type: 'string', example: '2026-11' },
                income: { type: 'integer', example: 5300000 },
                expense: { type: 'integer', example: 1300000, description: '"Tổng chi" of the month' },
              },
            },
          },
        },
      },
      SpendByJar: {
        type: 'object',
        properties: {
          month: { type: 'string', example: '2026-11' },
          total: { type: 'integer', example: 1300000, description: 'Equals "Tổng chi" of the month' },
          items: {
            type: 'array',
            description: 'Biggest first; only sources with spending.',
            items: {
              type: 'object',
              properties: {
                kind: {
                  type: 'string',
                  enum: ['jar', 'wallet', 'card'],
                  description: 'jar = spent from a jar; wallet = from the wallet; card = from a linked card / bank',
                },
                id: { type: 'string', nullable: true, description: 'Jar id (null for wallet / card)' },
                label: {
                  type: 'string',
                  example: 'Thiết yếu',
                  description: 'Current jar name; a deleted jar keeps the label of its transactions',
                },
                color: { type: 'string', nullable: true, example: '#4CAF50', description: 'Jar colour; null for wallet / card' },
                icon: { type: 'string', nullable: true },
                amount: { type: 'integer', example: 550000 },
                percent: { type: 'number', example: 42.3, description: 'Share of total, 1 decimal' },
              },
            },
          },
        },
      },
      SweepJars: {
        type: 'object',
        required: ['jarIds'],
        additionalProperties: false,
        properties: {
          jarIds: {
            type: 'array',
            minItems: 1,
            maxItems: 20,
            uniqueItems: true,
            items: { type: 'string' },
            description: 'Jars to empty into the wallet (1…20, no repeats)',
          },
        },
      },
      SweepResult: {
        type: 'object',
        properties: {
          total: { type: 'integer', example: 850001, description: 'Money added to the wallet' },
          items: {
            type: 'array',
            description: 'Only jars that had money (jars with 0 are skipped)',
            items: {
              type: 'object',
              properties: { jarId: { type: 'string' }, jarName: { type: 'string' }, amount: { type: 'integer' } },
            },
          },
          transactions: {
            type: 'array',
            description: 'One internal jarTransfer (jar → wallet, note "Gom tiền về Ví") per jar; not counted as spending.',
            items: { $ref: '#/components/schemas/Transaction' },
          },
        },
      },
      NotificationList: {
        type: 'object',
        properties: {
          unreadCount: { type: 'integer', example: 2, description: 'All unread notifications, not only this page' },
          items: { type: 'array', description: 'Newest first', items: { $ref: '#/components/schemas/Notification' } },
        },
      },
      TransactionHistory: {
        type: 'object',
        properties: {
          month: { type: 'string', example: '2026-11' },
          totalSpent: { type: 'integer', example: 150000 },
          previousMonth: { type: 'string', example: '2026-10' },
          previousTotalSpent: { type: 'integer', example: 200000 },
          changePercent: {
            type: 'number',
            nullable: true,
            example: -25,
            description: '(totalSpent − previousTotalSpent) / previousTotalSpent × 100, 1 decimal; null if previous is 0',
          },
          items: {
            type: 'array',
            description: 'Newest first',
            items: { $ref: '#/components/schemas/Transaction' },
          },
        },
      },
    },
  },
  paths: {
    '/health': {
      get: {
        tags: ['System'],
        summary: 'Health check (no token). Also used by the app to wake the server.',
        responses: { 200: { description: 'OK', content: json('Health') } },
      },
    },
    '/api/v1/auth/otp/request': {
      post: {
        tags: ['Auth'],
        summary: 'Send a 6-digit sign-up OTP to a phone number (simulated)',
        description:
          'Code valid 5 minutes; a new request is allowed 30 seconds after the previous one and resets the attempts.',
        requestBody: { required: true, content: json('OtpRequest') },
        responses: {
          200: { description: 'Code sent', content: json('OtpChallenge') },
          409: errorResponse('phone_taken (number already registered)'),
          422: errorResponse('validation_error'),
          429: errorResponse('otp_resend_too_soon (see Retry-After header)'),
        },
      },
    },
    '/api/v1/auth/otp/verify': {
      post: {
        tags: ['Auth'],
        summary: 'Check the OTP; marks the phone as verified for 10 minutes',
        requestBody: { required: true, content: json('OtpVerify') },
        responses: {
          200: { description: 'Verified', content: json('OtpVerified') },
          400: errorResponse('otp_invalid (wrong code), otp_expired, otp_not_requested'),
          422: errorResponse('validation_error'),
          429: errorResponse('otp_too_many_attempts (5 wrong codes; request a new code)'),
        },
      },
    },
    '/api/v1/auth/forgot-password/request': {
      post: {
        tags: ['Auth'],
        summary: 'Forgot password: send a reset code to a registered phone',
        description:
          'Always the same 200 answer whether the number is registered or not (no account enumeration); a code is ' +
          `only created and sent for registered numbers. Limits per number (any number): one request every ` +
          `${RESET_RESEND_SECONDS} s, ${RESET_MAX_PER_HOUR} per hour → 429 \`rate_limited\` + Retry-After. ` +
          'Demo only: the mock SMS gateway returns `demoCode` when a code was really sent.',
        requestBody: { required: true, content: json('OtpRequest') },
        responses: {
          200: {
            description: 'Accepted',
            content: {
              'application/json': {
                schema: {
                  type: 'object',
                  properties: {
                    message: { type: 'string', example: GENERIC_RESET_MESSAGE },
                    expiresInSeconds: { type: 'integer', example: 300 },
                    resendAfterSeconds: { type: 'integer', example: RESET_RESEND_SECONDS },
                    demoCode: { type: 'string', example: '042917', description: 'Mock SMS gateway only' },
                  },
                },
              },
            },
          },
          422: errorResponse('validation_error'),
          429: errorResponse('rate_limited (Retry-After header)'),
        },
      },
    },
    '/api/v1/auth/forgot-password/reset': {
      post: {
        tags: ['Auth'],
        summary: 'Forgot password: set a new password with the code',
        description:
          'Code valid 5 minutes, one use, locked after 5 wrong tries. New password: at least 8 characters with ' +
          'letters and digits (same rule as sign-up). Success revokes every session and writes a notification. ' +
          'If the account update fails after the code was used: 503 `reset_failed` (request a new code).',
        requestBody: {
          required: true,
          content: {
            'application/json': {
              schema: {
                type: 'object',
                required: ['phone', 'otp', 'newPassword'],
                additionalProperties: false,
                properties: {
                  phone: { type: 'string', pattern: '^0\\d{9}$', example: '0912345678' },
                  otp: { type: 'string', pattern: '^\\d{6}$', example: '042917' },
                  newPassword: { type: 'string', minLength: 8, example: 'matkhaumoi9' },
                },
              },
            },
          },
        },
        responses: {
          200: {
            description: 'Password changed',
            content: {
              'application/json': {
                schema: { type: 'object', properties: { reset: { type: 'boolean', example: true } } },
              },
            },
          },
          400: errorResponse('otp_invalid (wrong / unknown / used code), otp_expired'),
          422: errorResponse('weak_password, validation_error'),
          429: errorResponse('too_many_attempts (5 wrong codes; request a new code)'),
          503: errorResponse('reset_failed'),
        },
      },
    },
    '/api/v1/users': {
      post: {
        tags: ['Users'],
        summary: 'Create the profile of the signed-in user (+ account number and 6 default jars)',
        description:
          'The token must belong to the internal Firebase account of `phone` (`<phone>@smartjars.example.com`) ' +
          'and the phone must have been verified by OTP within the last 10 minutes; the verification is consumed. ' +
          'Idempotent: calling again for an existing user returns 200 with the existing profile and creates nothing.',
        security: [{ bearerAuth: [] }],
        requestBody: { required: true, content: json('CreateUser') },
        responses: {
          201: { description: 'Created', content: json('User') },
          200: { description: 'Already existed', content: json('User') },
          401: errorResponse('Missing/invalid token (unauthorized, invalid_token, token_expired)'),
          403: errorResponse('phone_mismatch (token is not this phone\'s account), phone_not_verified'),
          409: errorResponse('phone_taken'),
          422: errorResponse('validation_error / invalid_json'),
        },
      },
    },
    '/api/v1/users/me': {
      get: {
        tags: ['Users'],
        summary: 'Get my profile',
        security: [{ bearerAuth: [] }],
        responses: {
          200: { description: 'OK', content: json('User') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('user_not_found'),
        },
      },
      patch: {
        tags: ['Users'],
        summary: 'Update my display name and/or avatar',
        security: [{ bearerAuth: [] }],
        requestBody: { required: true, content: json('UpdateUser') },
        responses: {
          200: { description: 'OK', content: json('User') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('user_not_found'),
          422: errorResponse('validation_error'),
        },
      },
    },
    '/api/v1/accounts/{accountNo}': {
      get: {
        tags: ['Accounts'],
        summary: 'Look up a Smart Jars account (recipient) by account number / phone',
        security: [{ bearerAuth: [] }],
        parameters: [
          {
            name: 'accountNo',
            in: 'path',
            required: true,
            schema: { type: 'string', pattern: '^0\\d{9}$' },
          },
        ],
        responses: {
          200: { description: 'OK', content: json('Account') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('account_not_found'),
          422: errorResponse('validation_error'),
        },
      },
    },
    '/api/v1/jars': {
      get: {
        tags: ['Jars'],
        summary: 'List my jars (ordered)',
        security: [{ bearerAuth: [] }],
        responses: {
          200: {
            description: 'OK',
            content: {
              'application/json': { schema: { type: 'array', items: { $ref: '#/components/schemas/Jar' } } },
            },
          },
          401: errorResponse('Unauthorized'),
          404: errorResponse('user_not_found'),
        },
      },
      post: {
        tags: ['Jars'],
        summary: 'Create a jar (balance 0, placed last)',
        security: [{ bearerAuth: [] }],
        requestBody: { required: true, content: json('CreateJar') },
        responses: {
          201: { description: 'Created', content: json('Jar') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('user_not_found'),
          409: errorResponse('jar_name_taken (case-insensitive)'),
          422: errorResponse('validation_error'),
        },
      },
    },
    '/api/v1/jars/{id}': {
      parameters: [jarIdParam],
      patch: {
        tags: ['Jars'],
        summary: 'Rename / restyle a jar (balance cannot be changed here)',
        security: [{ bearerAuth: [] }],
        requestBody: { required: true, content: json('UpdateJar') },
        responses: {
          200: { description: 'OK', content: json('Jar') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('jar_not_found'),
          409: errorResponse('jar_name_taken'),
          422: errorResponse('validation_error'),
        },
      },
      delete: {
        tags: ['Jars'],
        summary: 'Delete an empty jar',
        security: [{ bearerAuth: [] }],
        responses: {
          204: { description: 'Deleted' },
          401: errorResponse('Unauthorized'),
          404: errorResponse('jar_not_found'),
          409: errorResponse('jar_not_empty (move the money out first)'),
        },
      },
    },
    '/api/v1/plan': {
      get: {
        tags: ['Plan'],
        summary: 'The monthly plan (or the 6-jar defaults when none is saved)',
        security: [{ bearerAuth: [] }],
        responses: {
          200: { description: 'OK', content: json('Plan') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('user_not_found'),
        },
      },
      put: {
        tags: ['Plan'],
        summary: 'Save the monthly plan',
        description:
          'Total of the percents must be 100. The plan repeats every month until edited. Re-derives the spending ' +
          'limits of the jars; the alert flags are re-set to the present state, no notification is sent by this call.',
        security: [{ bearerAuth: [] }],
        requestBody: { required: true, content: json('SavePlan') },
        responses: {
          200: { description: 'Saved', content: json('Plan') },
          400: errorResponse('plan_percent_not_100'),
          401: errorResponse('Unauthorized'),
          404: errorResponse('jar_not_found (a percent names a jar that is not yours)'),
          422: errorResponse('validation_error (income 1…MAX_AMOUNT, percents whole 0…100)'),
        },
      },
    },
    '/api/v1/plan/progress': {
      get: {
        tags: ['Plan'],
        summary: 'Plan vs. reality for a month',
        description:
          'Uses the plan as it is now (plans are not versioned). Without a plan: 200 with hasPlan false. ' +
          'Months are cut at Vietnamese midnight.',
        security: [{ bearerAuth: [] }],
        parameters: [
          {
            name: 'month',
            in: 'query',
            required: false,
            schema: { type: 'string', pattern: '^\\d{4}-(0[1-9]|1[0-2])$', example: '2026-11' },
            description: 'YYYY-MM, default: the current month',
          },
        ],
        responses: {
          200: { description: 'OK', content: json('PlanProgress') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('user_not_found'),
          422: errorResponse('validation_error (bad month)'),
        },
      },
    },
    '/api/v1/plan/distribute': {
      post: {
        tags: ['Plan'],
        summary: 'Split money from the wallet into the jars by the plan',
        description:
          'In ONE Firestore transaction: wallet − amount, each jar + its share (same rounding as the plan), one ' +
          'jarTransfer per jar and one notification. Not enough money in the wallet → 400 and nothing changes. ' +
          'The jarTransfers are internal, so "Tổng chi" is not affected.',
        security: [{ bearerAuth: [] }],
        requestBody: { required: true, content: json('Distribute') },
        responses: {
          201: { description: 'Done', content: json('Distribution') },
          400: errorResponse('insufficient_balance, plan_percent_not_100 (e.g. after deleting a jar)'),
          401: errorResponse('Unauthorized'),
          404: errorResponse('plan_not_found'),
          422: errorResponse('validation_error'),
        },
      },
    },
    '/api/v1/jars/transfers': {
      post: {
        tags: ['Jars'],
        summary: 'Move money between my wallet and jars',
        description: 'wallet → jar, jar → jar or jar → wallet. Writes a `jarTransfer` transaction and a notification.',
        security: [{ bearerAuth: [] }],
        requestBody: { required: true, content: json('JarTransfer') },
        responses: {
          201: { description: 'Done', content: json('Transaction') },
          400: errorResponse('insufficient_balance, same_source_target'),
          401: errorResponse('Unauthorized'),
          404: errorResponse('jar_not_found, user_not_found'),
          422: errorResponse('validation_error'),
        },
      },
    },
    '/api/v1/jars/sweep': {
      post: {
        tags: ['Jars'],
        summary: 'Sweep the money of several jars into the wallet',
        description:
          'In ONE Firestore transaction: wallet + total, each selected jar → 0, one jarTransfer per jar with money and ' +
          'one summary notification. Jars with a balance of 0 are skipped. A jar that is not yours → 404 and nothing ' +
          'changes. Not spending: "Tổng chi" and the plan counters are untouched.',
        security: [{ bearerAuth: [] }],
        requestBody: { required: true, content: json('SweepJars') },
        responses: {
          201: { description: 'Done', content: json('SweepResult') },
          400: errorResponse('nothing_to_sweep (all selected jars are empty)'),
          401: errorResponse('Unauthorized'),
          404: errorResponse('jar_not_found, user_not_found'),
          422: errorResponse('validation_error (1…20 distinct ids)'),
        },
      },
    },
    '/api/v1/expenses': {
      post: {
        tags: ['Expenses'],
        summary: 'Record spending from a jar',
        description: 'Decreases the jar balance; writes an `expense` transaction (direction out) and a notification.',
        security: [{ bearerAuth: [] }],
        requestBody: { required: true, content: json('CreateExpense') },
        responses: {
          201: { description: 'Recorded', content: json('Transaction') },
          400: errorResponse('insufficient_balance'),
          401: errorResponse('Unauthorized'),
          404: errorResponse('jar_not_found, user_not_found'),
          422: errorResponse('validation_error (also spentAt in the future)'),
        },
      },
    },
    '/api/v1/linked-banks': {
      get: {
        tags: ['Linked banks'],
        summary: 'List my linked banks (oldest first)',
        security: [{ bearerAuth: [] }],
        responses: {
          200: {
            description: 'OK',
            content: {
              'application/json': { schema: { type: 'array', items: { $ref: '#/components/schemas/LinkedBank' } } },
            },
          },
          401: errorResponse('Unauthorized'),
          404: errorResponse('user_not_found'),
        },
      },
      post: {
        tags: ['Linked banks'],
        summary: `Link a card / bank account (at most ${MAX_LINKED_BANKS})`,
        security: [{ bearerAuth: [] }],
        requestBody: { required: true, content: json('CreateLinkedBank') },
        responses: {
          201: { description: 'Linked', content: json('LinkedBank') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('user_not_found'),
          409: errorResponse('bank_already_linked (same bankBin + accountNumber), linked_bank_limit'),
          422: errorResponse('validation_error'),
        },
      },
    },
    '/api/v1/linked-banks/{id}': {
      parameters: [idParam('Linked bank id')],
      delete: {
        tags: ['Linked banks'],
        summary: 'Unlink a card / bank account',
        security: [{ bearerAuth: [] }],
        responses: {
          204: { description: 'Deleted' },
          401: errorResponse('Unauthorized'),
          404: errorResponse('linked_bank_not_found'),
        },
      },
    },
    '/api/v1/topups': {
      post: {
        tags: ['Top-ups & withdrawals'],
        summary: 'Top up the wallet or a jar from a linked bank',
        description:
          'Writes a `topup` transaction (direction in) and a notification. ' +
          `Amount above ${BANK_TX_LIMIT} → 201 with status failed, balance unchanged.`,
        security: [{ bearerAuth: [] }],
        requestBody: { required: true, content: json('Topup') },
        responses: {
          201: { description: 'Processed (check `status`)', content: json('Transaction') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('linked_bank_not_found, jar_not_found, user_not_found'),
          422: errorResponse('validation_error'),
        },
      },
    },
    '/api/v1/withdrawals': {
      post: {
        tags: ['Top-ups & withdrawals'],
        summary: 'Withdraw from the wallet or a savings jar to a linked bank',
        description:
          'Writes a `withdraw` transaction (direction out) and a notification. Errors 400 are returned before ' +
          `the bank is asked and record nothing. Amount above ${BANK_TX_LIMIT} → 201 with status failed.`,
        security: [{ bearerAuth: [] }],
        requestBody: { required: true, content: json('Withdrawal') },
        responses: {
          201: { description: 'Processed (check `status`)', content: json('Transaction') },
          400: errorResponse('insufficient_balance, jar_not_savings'),
          401: errorResponse('Unauthorized'),
          404: errorResponse('linked_bank_not_found, jar_not_found, user_not_found'),
          422: errorResponse('validation_error'),
        },
      },
    },
    '/api/v1/transactions': {
      get: {
        tags: ['Transactions'],
        summary: 'My transactions of one month + total spent vs previous month',
        security: [{ bearerAuth: [] }],
        parameters: [
          {
            name: 'month',
            in: 'query',
            required: false,
            description: 'YYYY-MM (Vietnam time). Default: current month.',
            schema: { type: 'string', pattern: '^\\d{4}-(0[1-9]|1[0-2])$', example: '2026-11' },
          },
        ],
        responses: {
          200: { description: 'OK', content: json('TransactionHistory') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('user_not_found'),
          422: errorResponse('validation_error (bad month)'),
        },
      },
    },
    '/api/v1/stats/monthly': {
      get: {
        tags: ['Stats'],
        summary: 'Income and spending of the last N months',
        security: [{ bearerAuth: [] }],
        parameters: [
          {
            name: 'months',
            in: 'query',
            required: false,
            schema: { type: 'integer', minimum: 1, maximum: 12, default: 6 },
            description: 'How many months, ending with the current one',
          },
        ],
        responses: {
          200: { description: 'OK', content: json('MonthlyStats') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('user_not_found'),
          422: errorResponse('validation_error (months must be 1…12)'),
        },
      },
    },
    '/api/v1/stats/by-jar': {
      get: {
        tags: ['Stats'],
        summary: 'Spending of a month by jar / wallet / card',
        description: '"total" equals totalSpent of GET /transactions?month= for the same month.',
        security: [{ bearerAuth: [] }],
        parameters: [
          {
            name: 'month',
            in: 'query',
            required: false,
            schema: { type: 'string', pattern: '^\\d{4}-(0[1-9]|1[0-2])$', example: '2026-11' },
            description: 'YYYY-MM, default: the current month',
          },
        ],
        responses: {
          200: { description: 'OK', content: json('SpendByJar') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('user_not_found'),
          422: errorResponse('validation_error (bad month)'),
        },
      },
    },
    '/api/v1/transactions/search': {
      get: {
        tags: ['Transactions'],
        summary: 'Search my whole history',
        description:
          'Matches title, note, code and source/target labels, ignoring case and Vietnamese diacritics ' +
          '("chuyen tien" finds "Chuyển tiền"). A numeric query ("200.000") also matches amounts containing ' +
          `those digits. Newest first. Scans at most the newest ${MAX_SEARCH_SCAN} transactions.`,
        security: [{ bearerAuth: [] }],
        parameters: [
          { name: 'q', in: 'query', required: true, schema: { type: 'string', minLength: 1, maxLength: 100 } },
          {
            name: 'limit',
            in: 'query',
            required: false,
            schema: { type: 'integer', minimum: 1, maximum: 200, default: 50 },
          },
        ],
        responses: {
          200: {
            description: 'OK',
            content: {
              'application/json': {
                schema: {
                  type: 'object',
                  properties: {
                    query: { type: 'string', example: 'chuyen tien' },
                    items: { type: 'array', items: { $ref: '#/components/schemas/Transaction' } },
                  },
                },
              },
            },
          },
          401: errorResponse('Unauthorized'),
          404: errorResponse('user_not_found'),
          422: errorResponse('validation_error (q missing/empty, bad limit)'),
        },
      },
    },
    '/api/v1/transactions/{id}': {
      parameters: [idParam('Transaction id')],
      get: {
        tags: ['Transactions'],
        summary: 'One of my transactions',
        security: [{ bearerAuth: [] }],
        responses: {
          200: { description: 'OK', content: json('Transaction') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('transaction_not_found'),
        },
      },
    },
    '/api/v1/transactions/{id}/refund-request': {
      parameters: [idParam('Transaction id')],
      post: {
        tags: ['Transactions'],
        summary: 'Ask to refund / cancel a payment ("Yêu cầu hoàn/hủy")',
        description:
          `Only successful \`${REFUNDABLE_TYPES.join('`, `')}\` transactions, within ${REFUND_WINDOW_DAYS} days, once. ` +
          'Simulated: the status becomes `refundRequested` (with time and reason) and a notification is written; no ' +
          'money moves and the recipient side of a transfer is unchanged. Still counted in `totalSpent`.',
        security: [{ bearerAuth: [] }],
        requestBody: {
          required: false,
          content: {
            'application/json': {
              schema: {
                type: 'object',
                additionalProperties: false,
                properties: { reason: { type: 'string', maxLength: 200, example: 'Hàng bị lỗi' } },
              },
            },
          },
        },
        responses: {
          200: { description: 'Updated transaction', content: json('Transaction') },
          400: errorResponse('not_refundable, refund_window_expired'),
          401: errorResponse('Unauthorized'),
          404: errorResponse('transaction_not_found, user_not_found'),
          409: errorResponse('refund_already_requested'),
          422: errorResponse('validation_error'),
        },
      },
    },
    '/api/v1/phone-topups': {
      post: {
        tags: ['Phone top-ups'],
        summary: 'Top up a mobile number from the wallet or a jar',
        description:
          'Writes a `phoneTopup` transaction (direction out, category bills) with an `order` (order code `TU…`) and a ' +
          'notification. Errors 400/404 are returned before the carrier is asked and record nothing.',
        security: [{ bearerAuth: [] }],
        requestBody: {
          required: true,
          content: {
            'application/json': {
              schema: {
                type: 'object',
                required: ['phone', 'amount', 'from'],
                additionalProperties: false,
                properties: {
                  phone: { type: 'string', pattern: '^0\\d{9}$', example: '0987654321' },
                  amount: { type: 'integer', enum: [...TOPUP_AMOUNTS], example: 50000 },
                  from: { $ref: '#/components/schemas/TransferEndpoint' },
                },
              },
              example: { phone: '0987654321', amount: 50000, from: { kind: 'wallet' } },
            },
          },
        },
        responses: {
          201: { description: 'Processed (check `status`)', content: json('Transaction') },
          400: errorResponse('insufficient_balance, unsupported_carrier'),
          401: errorResponse('Unauthorized'),
          404: errorResponse('jar_not_found, user_not_found'),
          422: errorResponse('validation_error'),
        },
      },
    },
    '/api/v1/transfers': {
      post: {
        tags: ['Transfers'],
        summary: 'Send money to another user or a bank account',
        description:
          'To a user: one Firestore transaction debits the source, credits the recipient wallet, writes `p2pOut` ' +
          '(sender) and `p2pIn` (recipient) and a notification for each. To a bank: `bankTransfer`. ' +
          'Returns the sender transaction. Errors 400/404 are returned before the bank is asked and record nothing.',
        security: [{ bearerAuth: [] }],
        requestBody: { required: true, content: json('Transfer') },
        responses: {
          201: { description: 'Processed (check `status`)', content: json('Transaction') },
          400: errorResponse('insufficient_balance, jar_not_savings, self_transfer'),
          401: errorResponse('Unauthorized'),
          404: errorResponse('account_not_found, jar_not_found, linked_bank_not_found, user_not_found'),
          422: errorResponse('validation_error'),
        },
      },
    },
    '/api/v1/notifications': {
      get: {
        tags: ['Notifications'],
        summary: 'My notifications (newest first) and the unread count',
        security: [{ bearerAuth: [] }],
        parameters: [
          {
            name: 'limit',
            in: 'query',
            required: false,
            schema: { type: 'integer', minimum: 1, maximum: 100, default: 50 },
          },
        ],
        responses: {
          200: { description: 'OK', content: json('NotificationList') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('user_not_found'),
          422: errorResponse('validation_error'),
        },
      },
    },
    '/api/v1/notifications/read-all': {
      post: {
        tags: ['Notifications'],
        summary: 'Mark all my notifications read',
        security: [{ bearerAuth: [] }],
        responses: {
          200: {
            description: 'Number of notifications changed',
            content: {
              'application/json': {
                schema: { type: 'object', properties: { updated: { type: 'integer', example: 3 } } },
              },
            },
          },
          401: errorResponse('Unauthorized'),
          404: errorResponse('user_not_found'),
        },
      },
    },
    '/api/v1/notifications/{id}/read': {
      parameters: [idParam('Notification id')],
      post: {
        tags: ['Notifications'],
        summary: 'Mark one of my notifications read',
        security: [{ bearerAuth: [] }],
        responses: {
          200: { description: 'OK', content: json('Notification') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('notification_not_found (also when it belongs to someone else)'),
        },
      },
    },
    '/api/v1/receipts/scan': {
      post: {
        tags: ['Receipts'],
        summary: 'Read a receipt photo (writes nothing)',
        description:
          'Errors: 422 `validation_error` / `image_too_large` (bad image, not counted), 422 `receipt_unreadable`, ' +
          '429 `ocr_rate_limited`, 503 `ocr_quota_exceeded` / `ocr_unavailable`, 504 `ocr_timeout` (the app then ' +
          'falls back to on-device OCR).',
        security: [{ bearerAuth: [] }],
        requestBody: { required: true, content: json('ScanReceipt') },
        responses: {
          200: { description: 'Draft to review', content: json('ReceiptDraft') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('user_not_found'),
          413: errorResponse('payload_too_large (body above 6 MB)'),
          422: errorResponse('validation_error, image_too_large, receipt_unreadable'),
          429: errorResponse('ocr_rate_limited (Retry-After header)'),
          503: errorResponse('ocr_quota_exceeded, ocr_unavailable'),
          504: errorResponse('ocr_timeout'),
        },
      },
    },
    '/api/v1/receipts': {
      get: {
        tags: ['Receipts'],
        summary: 'My receipts of a month with totals per category',
        description: 'Month by purchase date (Vietnam calendar); default the current month.',
        security: [{ bearerAuth: [] }],
        parameters: [
          { name: 'month', in: 'query', required: false, schema: { type: 'string', example: '2026-11' } },
          { name: 'category', in: 'query', required: false, schema: { type: 'string', enum: EXPENSE_CATEGORIES } },
        ],
        responses: {
          200: { description: 'OK', content: json('ReceiptList') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('user_not_found'),
          422: errorResponse('validation_error'),
        },
      },
      post: {
        tags: ['Receipts'],
        summary: 'Save a reviewed receipt as an expense',
        security: [{ bearerAuth: [] }],
        requestBody: { required: true, content: json('CreateReceipt') },
        responses: {
          201: {
            description: 'Saved',
            content: {
              'application/json': {
                schema: {
                  type: 'object',
                  properties: {
                    receipt: { $ref: '#/components/schemas/Receipt' },
                    transaction: { $ref: '#/components/schemas/Transaction' },
                  },
                },
              },
            },
          },
          400: errorResponse('insufficient_balance'),
          401: errorResponse('Unauthorized'),
          404: errorResponse('jar_not_found, user_not_found'),
          422: errorResponse('validation_error, image_too_large'),
        },
      },
    },
    '/api/v1/receipts/{id}': {
      parameters: [idParam('Receipt id')],
      get: {
        tags: ['Receipts'],
        summary: 'One of my receipts (with image)',
        security: [{ bearerAuth: [] }],
        responses: {
          200: { description: 'OK', content: json('Receipt') },
          401: errorResponse('Unauthorized'),
          404: errorResponse('receipt_not_found'),
        },
      },
    },
  },
};
