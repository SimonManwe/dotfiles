import type { Db } from "../db";
import { calculateTotal } from "../pricing";
import { findItemsByOrderIds, findOrdersByCustomer } from "./repository";
import type { OrderItem, OrderSummary } from "./types";

export const PAGE_SIZE = 20;

export async function listOrders(
  db: Db,
  customerId: string,
  page: number,
): Promise<OrderSummary[]> {
  const orders = await findOrdersByCustomer(
    db,
    customerId,
    PAGE_SIZE,
    (page - 1) * PAGE_SIZE,
  );
  const items = await findItemsByOrderIds(
    db,
    orders.map((order) => order.id),
  );

  const itemsByOrder = new Map<string, OrderItem[]>();
  for (const item of items) {
    const orderItems = itemsByOrder.get(item.orderId);
    if (orderItems === undefined) {
      itemsByOrder.set(item.orderId, [item]);
    } else {
      orderItems.push(item);
    }
  }

  return orders.map((order) => {
    const orderItems = itemsByOrder.get(order.id) ?? [];
    return {
      id: order.id,
      createdAt: order.createdAt,
      items: orderItems,
      totalCents: calculateTotal(orderItems),
    };
  });
}
