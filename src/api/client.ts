// Cliente de API del frontend. HOY ES UN MOCK EN MEMORIA que imita las reglas del
// servidor (rol, alcance, bloqueo, reclamación atómica). No hay servidor ni Tangem.
// Cuando exista el API real, solo cambia esta implementación; las pantallas no.
import { ALTERED_DESTINATION, DEMO_USERS, REGISTERED_DESTINATION, SUPPLIERS, seedOrders } from '../mocks/data'
import {
  ApiError,
  type CreateOrderInput,
  type OrderDetail,
  type OrderEvent,
  type OrderSummary,
  type Role,
  type SessionUser,
  type Supplier,
} from '../types.provisional'

// Modo de datos explícito. `demo` (por defecto): mock en memoria para el hackathon, con datos ficticios.
// `api`: datos, permisos e historial los pone el servidor (VITE_DATA_MODE=api). Todavía no hay rutas del
// equipo 1 ejecutables, así que en ese modo solo se comprueba el estado del servicio (ver `probeService`).
export const IS_MOCK = import.meta.env.VITE_DATA_MODE !== 'api'
export const MOCK_ACCESS_CODE = 'demo'

export type MockReviewOutcome = 'ok' | 'failed' | 'uncertain' | 'off' | 'simulated'
// La demostración muestra por defecto «Revisión solicitada (simulación)», siempre rotulada como simulación.
export const mockControl: { reviewOutcome: MockReviewOutcome } = { reviewOutcome: 'ok' }

// Estado del servicio en modo `api`: lee /api/session. Si la red falla, responde 5xx o no devuelve JSON,
// el servicio no está disponible y la interfaz lo dice en lugar de mostrar datos inventados.
export async function probeService(): Promise<'up' | 'down'> {
  try {
    const res = await fetch('/api/session', { credentials: 'same-origin', headers: { Accept: 'application/json' } })
    const isJson = (res.headers.get('content-type') ?? '').includes('application/json')
    return res.status < 500 && isJson ? 'up' : 'down'
  } catch {
    return 'down'
  }
}

let session: SessionUser | null = null
let orders: OrderDetail[] = seedOrders()
let seq = 100

const wait = (ms = 350) => new Promise<void>((resolve) => setTimeout(resolve, ms))
const nextId = (p: string) => `${p}-${++seq}`

function requireSession(): SessionUser {
  if (!session) throw new ApiError(401, 'unauthenticated', 'Inicia sesión para continuar.')
  return session
}

function visibleTo(user: SessionUser, o: OrderDetail): boolean {
  return user.role === 'owner' || o.createdByName === user.name
}

function ev(type: OrderEvent['type'], actor: string | null, reason: string | null = null, extra: Partial<OrderEvent> = {}): OrderEvent {
  return {
    id: nextId('e'),
    type,
    reason,
    createdAt: new Date().toISOString(),
    actorName: actor,
    integrationReference: null,
    simulated: false,
    ...extra,
  }
}

const toSummary = (o: OrderDetail): OrderSummary => ({
  id: o.id,
  supplierName: o.supplierName,
  concept: o.concept,
  amount: o.amount,
  asset: o.asset,
  network: o.network,
  status: o.status,
  createdAt: o.createdAt,
  createdByName: o.createdByName,
  reviewSimulated: o.reviewSimulated,
})

// Regla de red EVM del mock: sin distinguir mayúsculas. La regla real vive en el servidor.
const sameDestination = (a: string, b: string) => a.trim().toLowerCase() === b.trim().toLowerCase()

const mockApi = {
  async getSession(): Promise<SessionUser | null> {
    await wait(120)
    return session
  },

  async login(role: Role, code: string): Promise<SessionUser> {
    await wait()
    if (code.trim() !== MOCK_ACCESS_CODE) {
      throw new ApiError(401, 'unauthenticated', 'Código de acceso incorrecto.', { code: 'Revisa el código de demo.' })
    }
    session = DEMO_USERS[role]
    return session
  },

  async logout(): Promise<void> {
    await wait(100)
    session = null
  },

  async listSuppliers(): Promise<Supplier[]> {
    requireSession()
    await wait()
    return SUPPLIERS
  },

  async listOrders(): Promise<OrderSummary[]> {
    const user = requireSession()
    await wait()
    return orders
      .filter((o) => visibleTo(user, o))
      .map(toSummary)
      .sort((a, b) => b.createdAt.localeCompare(a.createdAt))
  },

  async getOrder(id: string): Promise<OrderDetail> {
    const user = requireSession()
    await wait()
    const found = orders.find((o) => o.id === id && visibleTo(user, o))
    if (!found) throw new ApiError(404, 'not_found', 'No encontramos esa orden.')
    return structuredClone(found)
  },

  async createOrder(input: CreateOrderInput): Promise<OrderDetail> {
    const user = requireSession()
    if (user.role !== 'accountant') throw new ApiError(403, 'forbidden', 'Solo el contador puede capturar órdenes.')
    await wait(500)
    const fields: Record<string, string> = {}
    const supplier = SUPPLIERS.find((s) => s.id === input.supplierId)
    if (!supplier) fields.supplierId = 'Elige un proveedor del catálogo.'
    if (!/^\d+(\.\d{1,6})?$/.test(input.amount) || Number(input.amount) <= 0) {
      fields.amount = 'Escribe un importe mayor que cero con punto decimal, por ejemplo 18450.00.'
    }
    if (!/^0x[0-9a-fA-F]{40}$/.test(input.requestedDestination.trim())) {
      fields.requestedDestination = 'Debe ser una dirección EVM: 0x y 40 caracteres hexadecimales.'
    }
    if (Object.keys(fields).length > 0 || !supplier) {
      throw new ApiError(422, 'validation', 'Revisa los campos marcados.', fields)
    }
    const blocked = !sameDestination(input.requestedDestination, REGISTERED_DESTINATION)
    const reason = blocked
      ? 'El destino solicitado no coincide con el destino registrado del proveedor en el catálogo.'
      : null
    const order: OrderDetail = {
      id: nextId('o'),
      supplierName: supplier.name,
      concept: input.concept?.trim() || 'Sin concepto',
      amount: Number(input.amount).toFixed(2),
      asset: supplier.asset,
      network: supplier.network,
      status: blocked ? 'blocked' : 'pending',
      createdAt: new Date().toISOString(),
      createdByName: user.name,
      reviewSimulated: false,
      registeredDestination: REGISTERED_DESTINATION,
      requestedDestination: input.requestedDestination.trim(),
      reason,
      events: [ev('created', user.name), ...(blocked ? [ev('blocked', null, reason)] : [])],
    }
    orders = [order, ...orders]
    return structuredClone(order)
  },

  async rejectOrder(id: string, reason: string): Promise<OrderDetail> {
    const user = requireSession()
    if (user.role !== 'owner') throw new ApiError(403, 'forbidden', 'Solo el dueño puede rechazar órdenes.')
    await wait()
    const o = orders.find((x) => x.id === id)
    if (!o) throw new ApiError(404, 'not_found', 'No encontramos esa orden.')
    if (o.status !== 'pending') throw new ApiError(409, 'conflict', 'La orden ya no está pendiente.')
    if (!reason.trim()) throw new ApiError(422, 'validation', 'Escribe el motivo del rechazo.', { reason: 'Obligatorio.' })
    o.status = 'rejected'
    o.reason = reason.trim()
    o.events.push(ev('rejected', user.name, reason.trim()))
    return structuredClone(o)
  },

  // Reclamación atómica: solo desde `pending`. Una orden bloqueada nunca llega a Tangem.
  async requestReview(id: string): Promise<OrderDetail> {
    const user = requireSession()
    if (user.role !== 'owner') throw new ApiError(403, 'forbidden', 'Solo el dueño puede solicitar revisión.')
    const o = orders.find((x) => x.id === id)
    if (!o) throw new ApiError(404, 'not_found', 'No encontramos esa orden.')
    if (o.status !== 'pending') {
      throw new ApiError(409, 'conflict', 'Esta orden ya tiene una solicitud activa o no está pendiente.')
    }
    o.status = 'review_in_progress'
    o.events.push(ev('review_started', user.name))
    await wait(1100)
    switch (mockControl.reviewOutcome) {
      case 'ok':
        // Mock: nunca es una confirmación de Tangem. El evento y la orden quedan marcados como simulados.
        o.status = 'review_requested'
        o.reviewSimulated = true
        o.events.push(
          ev('review_requested', null, 'Simulación. No es confirmación de Tangem.', {
            integrationReference: 'SIM-REF-0001',
            simulated: true,
          }),
        )
        break
      case 'failed':
        o.status = 'pending'
        o.events.push(ev('review_failed', null, 'Tangem rechazó la solicitud (resultado de ejemplo).'))
        break
      case 'uncertain':
        o.status = 'review_unconfirmed'
        o.events.push(ev('review_unconfirmed', null, 'Tiempo de espera agotado; no se sabe si Tangem creó la solicitud.'))
        break
      case 'simulated':
        o.status = 'pending'
        o.events.push(ev('review_simulated', null, 'Simulación. No es confirmación de Tangem.', { simulated: true }))
        break
      case 'off':
        o.status = 'pending'
        o.events.push(ev('review_unavailable', null, 'Tangem pendiente de conexión.'))
        throw new ApiError(503, 'tangem_unavailable', 'Tangem pendiente de conexión. La orden sigue pendiente.')
    }
    return structuredClone(o)
  },
}

// Modo `api` sin rutas conectadas: nada se inventa. Cada operación dice la verdad.
const notConnected = () => {
  throw new ApiError(501, 'not_connected', 'El servidor respondió, pero esta versión todavía no tiene conectadas sus rutas.')
}
const apiMode: typeof mockApi = {
  getSession: async () => null,
  login: async () => notConnected(),
  logout: async () => {},
  listSuppliers: async () => notConnected(),
  listOrders: async () => notConnected(),
  getOrder: async () => notConnected(),
  createOrder: async () => notConnected(),
  rejectOrder: async () => notConnected(),
  requestReview: async () => notConnected(),
}

export const api: typeof mockApi = IS_MOCK ? mockApi : apiMode

export { ALTERED_DESTINATION, REGISTERED_DESTINATION }
