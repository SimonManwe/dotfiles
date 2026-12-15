import type { OrderItem } from "./orders/types";
import { calculateTotal, formatPrice, shippingCostCents } from "./pricing";

export function invoiceLines(items: readonly OrderItem[]): string[] {
  const subtotalCents = calculateTotal(items);
  const shippingCents = shippingCostCents(subtotalCents);
  return [
    ...items.map(
      (item) =>
        `${item.quantity} × ${item.name}: ${formatPrice(item.quantity * item.unitPriceCents)}`,
    ),
    `Shipping: ${formatPrice(shippingCents)}`,
    `Total: ${formatPrice(subtotalCents + shippingCents)}`,
  ];
}
