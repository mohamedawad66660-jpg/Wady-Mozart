// عميل فوري (Pay at Fawry). التفعيل لا يعتمد أبداً على ما يصل في الإشعار؛
// السيرفر يسأل فوري مباشرة عن حالة الطلب بتوقيع من secureKey قبل أي تفعيل.
import crypto from 'node:crypto';

const sha256 = (s) => crypto.createHash('sha256').update(s).digest('hex');
export const money = (n) => Number(n).toFixed(2);

export function makeFawry({ merchantCode, secureKey, production = false }) {
  const base = production ? 'https://www.atfawry.com' : 'https://atfawry.fawrystaging.com';
  const enabled = !!(merchantCode && secureKey);

  async function charge({ merchantRefNum, userId, name, mobile, email, amount, description, itemId, expiryHours = 48 }) {
    const paymentMethod = 'PAYATFAWRY';
    const signature = sha256(merchantCode + merchantRefNum + userId + paymentMethod + money(amount) + secureKey);
    const body = {
      merchantCode, merchantRefNum,
      customerName: name || 'student',
      customerMobile: mobile, customerEmail: email,
      customerProfileId: userId,
      paymentMethod, currencyCode: 'EGP',
      amount: money(amount),
      description,
      paymentExpiry: Date.now() + expiryHours * 3600_000,
      chargeItems: [{ itemId, description, price: money(amount), quantity: 1 }],
      signature,
    };
    const r = await fetch(`${base}/ECommerceWeb/Fawry/payments/charge`, {
      method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body),
    });
    const j = await r.json().catch(() => ({}));
    if (!r.ok || Number(j.statusCode) !== 200 || !j.referenceNumber) {
      const e = new Error('fawry_charge_failed'); e.detail = { http: r.status, statusCode: j.statusCode, statusDescription: j.statusDescription }; throw e;
    }
    return { referenceNumber: String(j.referenceNumber), expiresAt: new Date(body.paymentExpiry) };
  }

  /** حالة الطلب من فوري مباشرة: { status: 'PAID'|'UNPAID'|'EXPIRED'|'CANCELED'|..., paid: number } */
  async function status(merchantRefNumber) {
    const signature = sha256(merchantCode + merchantRefNumber + secureKey);
    const qs = new URLSearchParams({ merchantCode, merchantRefNumber, signature });
    const r = await fetch(`${base}/ECommerceWeb/Fawry/payments/status/v2?${qs}`);
    const j = await r.json().catch(() => ({}));
    if (!r.ok) { const e = new Error('fawry_status_failed'); e.detail = { http: r.status }; throw e; }
    const st = String(j.paymentStatus || j.orderStatus || '').toUpperCase();
    return { status: st, paid: Number(j.paymentAmount ?? j.orderAmount ?? 0) };
  }

  return { enabled, charge, status };
}
