// TIPOS PROVISIONALES (frente web). Se sustituyen por `shared/contract.ts`
// cuando Integrante 2 publique el contrato v0. No editar `shared/` desde aquí.

export type Role = 'accountant' | 'owner'

export type OrderStatus =
  | 'pending'
  | 'blocked'
  | 'rejected'
  | 'review_in_progress'
  | 'review_requested'
  | 'review_unconfirmed'

export type EventType =
  | 'created'
  | 'blocked'
  | 'rejected'
  | 'review_started'
  | 'review_requested'
  | 'review_failed'
  | 'review_unconfirmed'
  | 'review_unavailable'
  | 'review_simulated'

export interface SessionUser {
  id: string
  name: string
  role: Role
  companyName: string
}

export interface Supplier {
  id: string
  name: string
  network: string
  asset: string
}

export interface OrderEvent {
  id: string
  type: EventType
  reason: string | null
  createdAt: string
  actorName: string | null
  integrationReference: string | null
  simulated: boolean
}

export interface OrderSummary {
  id: string
  supplierName: string
  /** Concepto de la compra (dato de la demostración; el contrato del API aún no lo define). */
  concept: string
  amount: string
  asset: string
  network: string
  status: OrderStatus
  createdAt: string
  createdByName: string
  /** La «Revisión solicitada» de esta orden viene de una simulación, no de Tangem. */
  reviewSimulated: boolean
}

export interface OrderDetail extends OrderSummary {
  registeredDestination: string
  requestedDestination: string
  reason: string | null
  events: OrderEvent[]
}

export interface CreateOrderInput {
  supplierId: string
  amount: string
  requestedDestination: string
  concept?: string
}

export type ApiErrorCode =
  | 'unauthenticated'
  | 'not_connected'
  | 'forbidden'
  | 'not_found'
  | 'conflict'
  | 'validation'
  | 'tangem_unavailable'

export class ApiError extends Error {
  readonly status: number
  readonly code: ApiErrorCode
  readonly fields: Record<string, string> | undefined

  constructor(
    status: number,
    code: ApiErrorCode,
    message: string,
    fields?: Record<string, string>,
  ) {
    super(message)
    this.status = status
    this.code = code
    this.fields = fields
  }
}
