/** Clinic invoice identity is independent of pharmacy tax-invoice branding. */
export const CLINIC_BILL_NAME = 'Prakash Clinic';
export const CLINIC_HMC_REG_NO = '36';

/**
 * Set VITE_CLINIC_BILL_EMAIL to the verified official clinic/pharmacy email
 * at frontend build time. Never fall back to Settings.emailId, which may be
 * a personal address. Until configured, clinic receipts omit the email line.
 */
export const CLINIC_BILL_EMAIL = String(import.meta.env.VITE_CLINIC_BILL_EMAIL || '').trim();
