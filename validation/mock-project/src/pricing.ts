import type { OrderItem } from "./orders/types";

/** Orders with a subtotal of 50 € or more ship free. */
export const FREE_SHIPPING_THRESHOLD_CENTS = 5000;
export const SHIPPING_FEE_CENTS = 495;

export function calculateTotal(items: readonly OrderItem[]): number {
  return items.reduce(
    (sum, item) => sum + item.quantity * item.unitPriceCents,
    0,
  );
}

export function shippingCostCents(subtotalCents: number): number {
  return subtotalCents >= FREE_SHIPPING_THRESHOLD_CENTS
    ? 0
    : SHIPPING_FEE_CENTS;
}

export function formatPrice(cents: number): string {
  return new Intl.NumberFormat("de-DE", {
    style: "currency",
    currency: "EUR",
  }).format(cents / 100);
}
