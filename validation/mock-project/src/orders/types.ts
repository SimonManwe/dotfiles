export interface Order {
  id: string;
  customerId: string;
  createdAt: string;
}

export interface OrderItem {
  orderId: string;
  sku: string;
  name: string;
  imageUrl: string;
  quantity: number;
  unitPriceCents: number;
}

export interface OrderSummary {
  id: string;
  createdAt: string;
  items: OrderItem[];
  totalCents: number;
}
