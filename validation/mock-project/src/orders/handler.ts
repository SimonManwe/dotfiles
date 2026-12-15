import type { Db } from "../db";
import type { Request, Response } from "../http";
import { listOrders } from "./service";
import type { OrderSummary } from "./types";

export async function handleListOrders(
  req: Request,
  db: Db,
): Promise<Response<OrderSummary[]>> {
  const page = Math.max(1, Number.parseInt(req.query.page ?? "1", 10) || 1);
  return { status: 200, body: await listOrders(db, req.customerId, page) };
}
