import type { Db } from "../db";
import type { Order, OrderItem } from "./types";

const ORDER_COLUMNS = "id, customer_id AS customerId, created_at AS createdAt";
const ITEM_COLUMNS =
  "order_id AS orderId, sku, name, image_url AS imageUrl, quantity, unit_price_cents AS unitPriceCents";

export function findOrdersByCustomer(
  db: Db,
  customerId: string,
  limit: number,
  offset: number,
): Promise<Order[]> {
  return db.query<Order>(
    `SELECT ${ORDER_COLUMNS} FROM orders WHERE customer_id = ? ORDER BY created_at DESC LIMIT ? OFFSET ?`,
    [customerId, limit, offset],
  );
}

export function findItemsByOrderIds(
  db: Db,
  orderIds: readonly string[],
): Promise<OrderItem[]> {
  if (orderIds.length === 0) {
    return Promise.resolve([]);
  }
  const placeholders = orderIds.map(() => "?").join(", ");
  return db.query<OrderItem>(
    `SELECT ${ITEM_COLUMNS} FROM order_items WHERE order_id IN (${placeholders})`,
    orderIds,
  );
}
