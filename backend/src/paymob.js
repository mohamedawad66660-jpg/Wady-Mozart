// بوابة Paymob: صفحة دفع موحّدة تشمل الفيزا/ماستركارد ومحافظ فودافون كاش/اتصالات كاش/وي كاش/أورانج كاش.
// العميل يختار وسيلة الدفع من صفحة Paymob نفسها، والتأكيد النهائي يجي من Webhook موقّع (HMAC).
import crypto from 'node:crypto';

export function makePaymob({ secretKey, publicKey, hmacSecret, integrationIds }) {
  const base = 'https://accept.paymob.com';
  const enabled = !!(secretKey && publicKey && hmacSecret && integrationIds?.length);

  async function createIntention({ merchantRefNum, amount, currency = 'EGP', name, email, mobile, description, notificationUrl, redirectionUrl, expiresIn = 3600 }) {
    const body = {
      amount: Math.round(Number(amount) * 100), // قروش
      currency,
      payment_methods: integrationIds,
      billing_data: {
        first_name: (name || 'Student').split(' ')[0] || 'Student',
        last_name: (name || 'Student').split(' ').slice(1).join(' ') || 'App',
        email: email || 'no-email@example.com',
        phone_number: mobile || '+201000000000',
        country: 'EG', city: 'NA', street: 'NA', building: 'NA', floor: 'NA', apartment: 'NA',
      },
      extras: { merchant_ref: merchantRefNum },
      special_reference: merchantRefNum,
      notification_url: notificationUrl,
      redirection_url: redirectionUrl,
      expiration: expiresIn,
      items: [{ name: description, amount: Math.round(Number(amount) * 100), quantity: 1 }],
    };
    const r = await fetch(`${base}/v1/intention/`, {
      method: 'POST',
      headers: { Authorization: `Token ${secretKey}`, 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    });
    const j = await r.json().catch(() => ({}));
    if (!r.ok || !j.client_secret) { const e = new Error('paymob_intention_failed'); e.detail = j; throw e; }
    return { clientSecret: j.client_secret, checkoutUrl: `${base}/unifiedcheckout/?publicKey=${publicKey}&clientSecret=${j.client_secret}` };
  }

  /** ترتيب الحقول وفق توثيق Paymob لإشعار المعاملة (Transaction Processed Callback). */
  const HMAC_FIELDS = [
    'amount_cents', 'created_at', 'currency', 'error_occured', 'has_parent_transaction', 'id',
    'integration_id', 'is_3d_secure', 'is_auth', 'is_capture', 'is_refunded', 'is_standalone_payment',
    'is_voided', 'order.id', 'owner', 'pending', 'source_data.pan', 'source_data.sub_type', 'source_data.type', 'success',
  ];
  const dig = (obj, path) => path.split('.').reduce((o, k) => (o == null ? o : o[k]), obj);

  function verifyHmac(obj, receivedHmac) {
    const concat = HMAC_FIELDS.map((f) => {
      const v = dig(obj, f);
      return v === undefined || v === null ? '' : String(v);
    }).join('');
    const expected = crypto.createHmac('sha512', hmacSecret).update(concat).digest('hex');
    try { return crypto.timingSafeEqual(Buffer.from(expected), Buffer.from(String(receivedHmac || ''))); }
    catch { return false; }
  }

  return { enabled, createIntention, verifyHmac };
}
