import type { OrderSummary } from "../orders/types";
import { formatPrice } from "../pricing";

interface OrderListProps {
  orders: readonly OrderSummary[];
}

export function OrderList({ orders }: OrderListProps) {
  if (orders.length === 0) {
    return <p>You have no orders yet.</p>;
  }

  return (
    <ul>
      {orders.map((order) => (
        <li key={order.id}>
          <span>{new Date(order.createdAt).toLocaleDateString("de-DE")}</span>
          <span>{formatPrice(order.totalCents)}</span>
        </li>
      ))}
    </ul>
  );
}
