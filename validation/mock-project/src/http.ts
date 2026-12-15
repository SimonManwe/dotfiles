export interface Request {
  /** The signed-in customer, set by the authentication middleware. */
  customerId: string;
  params: Readonly<Record<string, string>>;
  query: Readonly<Record<string, string | undefined>>;
}

export interface Response<T> {
  status: number;
  body: T;
}
