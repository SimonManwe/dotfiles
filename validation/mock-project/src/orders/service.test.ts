import { describe, expect, it } from "vitest";
import type { Db } from "../db";
import { listOrders, PAGE_SIZE } from "./service";
import type { Order, OrderItem } from "./types";

function order(id: string, customerId = "c1"): Order {
  return { id, customerId, createdAt: "2026-01-01T10:00:00Z" };
}

function item(
  orderId: string,
  quantity: number,
  unitPriceCents: number,
): OrderItem {
  return {
    orderId,
    sku: `sku-${orderId}`,
    name: `Product ${orderId}`,
    imageUrl: `/img/${orderId}.jpg`,
    quantity,
    unitPriceCents,
  };
}

function fakeDb(orders: Order[], items: OrderItem[]): Db {
  return {
    async query<T>(sql: string, params: readonly unknown[]): Promise<T[]> {
      let rows: unknown[];
      if (sql.includes("FROM orders")) {
        const [customerId, limit, offset] = params as [string, number, number];
        rows = orders
          .filter((candidate) => candidate.customerId === customerId)
          .slice(offset, offset + limit);
      } else {
        rows = items.filter((candidate) => params.includes(candidate.orderId));
      }
      return rows as T[];
    },
  };
}

describe("listOrders", () => {
  it("returns the customer's orders with their items and totals", async () => {
    const db = fakeDb(
      [order("o1"), order("o2"), order("o3", "c2")],
      [item("o1", 2, 1000), item("o2", 1, 250), item("o3", 1, 999)],
    );

    const result = await listOrders(db, "c1", 1);

    expect(result.map((summary) => [summary.id, summary.totalCents])).toEqual([
      ["o1", 2000],
      ["o2", 250],
    ]);
  });

  it("returns the requested page", async () => {
    const orders = Array.from({ length: PAGE_SIZE + 5 }, (_, index) =>
      order(`o${index}`),
    );

    const result = await listOrders(fakeDb(orders, []), "c1", 2);

    expect(result.map((summary) => summary.id)).toEqual([
      "o20",
      "o21",
      "o22",
      "o23",
      "o24",
    ]);
  });

  it("returns an empty list for a customer without orders", async () => {
    expect(await listOrders(fakeDb([], []), "c1", 1)).toEqual([]);
  });
});
