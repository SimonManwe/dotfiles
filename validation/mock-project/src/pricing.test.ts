import { describe, expect, it } from "vitest";
import type { OrderItem } from "./orders/types";
import {
  calculateTotal,
  FREE_SHIPPING_THRESHOLD_CENTS,
  formatPrice,
  SHIPPING_FEE_CENTS,
  shippingCostCents,
} from "./pricing";

function item(quantity: number, unitPriceCents: number): OrderItem {
  return {
    orderId: "o1",
    sku: "sku-1",
    name: "Product",
    imageUrl: "/img/sku-1.jpg",
    quantity,
    unitPriceCents,
  };
}

describe("calculateTotal", () => {
  it("sums quantity times unit price", () => {
    expect(calculateTotal([item(2, 1000), item(1, 250)])).toBe(2250);
  });
});

describe("shippingCostCents", () => {
  it("charges the fee below the threshold", () => {
    expect(shippingCostCents(FREE_SHIPPING_THRESHOLD_CENTS - 1)).toBe(
      SHIPPING_FEE_CENTS,
    );
  });

  it("ships free from the threshold on", () => {
    expect(shippingCostCents(FREE_SHIPPING_THRESHOLD_CENTS)).toBe(0);
  });
});

describe("formatPrice", () => {
  it("formats cents as euros", () => {
    expect(formatPrice(123456).replace(/\s/g, " ")).toBe("1.234,56 €");
  });
});
