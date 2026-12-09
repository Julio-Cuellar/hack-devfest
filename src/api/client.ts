// Cliente de API del frontend. Dos implementaciones con la misma forma:
// `demo` (por defecto): mock en memoria con datos ficticios.
// `api` (VITE_DATA_MODE=api): backend Spring con PostgreSQL y Tangem (simulado o no conectado).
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
// El API de la demo también usa proveedores y fondos ficticios. Solo `VITE_FICTITIOUS_DATA=false` quita la banda.
export const FICTITIOUS_DATA = import.meta.env.VITE_FICTITIOUS_DATA !== 'false'
// Origen del API real (VITE_API_BASE). Vacío = mismo origen que la app.
const API_BASE = String(import.meta.env.VITE_API_BASE ?? '').replace(/\/$/, '')

export type MockReviewOutcome = 'ok' | 'failed' | 'uncertain' | 'off' | 'simulated'
// La demostración muestra por defecto «Revisión solicitada (simulación)», siempre rotulada como simulación.
export const mockControl: { reviewOutcome: MockReviewOutcome } = { reviewOutcome: 'ok' }

// Estado del servicio en modo `api`: el servidor responde JSON en /api/me (401 sin token también cuenta).
// Si la red falla, responde 5xx o no devuelve JSON, la interfaz lo dice en lugar de mostrar datos inventados.
export async function probeService(): Promise<'up' | 'down'> {
  try {
    const res = await fetch(`${API_BASE}/api/me`, { headers: { Accept: 'application/json' } })
    const isJson = (res.headers.get('content-type') ?? '').includes('application/json')
    return res.status < 500 && isJson ? 'up' : 'down'
  } catch {
    return 'down'
  }
}

// Persistencia de la demostración en el navegador: las órdenes, decisiones e historial sobreviven a recargas.
const DEMO_KEY = 'boveda.demo.v2'
function loadDemo(): { session: SessionUser | null; orders: OrderDetail[]; seq: number } | null {
  try {
    const raw = localStorage.getItem(DEMO_KEY)
    if (!raw) return null
    const d = JSON.parse(raw)
    return Array.isArray(d.orders) && typeof d.seq === 'number' ? d : null
  } catch {
    return null
  }
}
const saved = loadDemo()
let session: SessionUser | null = saved?.session ?? null
let orders: OrderDetail[] = saved?.orders ?? seedOrders()
let seq = saved?.seq ?? 100
function saveDemo() {
  try { localStorage.setItem(DEMO_KEY, JSON.stringify({ session, orders, seq })) } catch { /* sin almacenamiento */ }
}
/** Vuelve la demostración a sus dos órdenes de ejemplo. */
export function resetDemo() {
  orders = seedOrders(); seq = 100; saveDemo()
}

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

// ===== Modo `api`: backend Spring (feat/backend-rest) =====
// Contrato: Authorization: Bearer <token>; el rol lo define el servidor (GET /api/me).
// El servidor no expone nombres de personas: se muestran por rol (solo el contador captura;
// solo el dueño rechaza y solicita revisión).

interface BEvent {
  id: string
  type: string
  reason: string | null
  integrationReference: string | null
  integrationMode: 'real' | 'simulated' | null
  createdAt: string
}
interface BOrder {
  id: string
  supplier: { id: string; name: string }
  amount: string
  network: string
  asset: string
  requestedDestination: string
  registeredDestinationSnapshot: string
  status: OrderDetail['status']
  reason: string | null
  createdAt: string
  events?: BEvent[] | null
}
interface BError {
  error?: { code?: string; message?: string; fields?: { field: string; message: string }[] }
}

const ROLE_LABEL: Record<Role, string> = { owner: 'Dueño', accountant: 'Contador' }
const TOKEN_KEY = 'boveda.apiToken'
const COMPANY = String(import.meta.env.VITE_COMPANY_NAME ?? 'Pyme Demo S.A.')

const store = {
  get(): string | null {
    try { return sessionStorage.getItem(TOKEN_KEY) } catch { return null }
  },
  set(v: string | null) {
    try { if (v) sessionStorage.setItem(TOKEN_KEY, v); else sessionStorage.removeItem(TOKEN_KEY) } catch { /* sin almacenamiento */ }
  },
}
let apiToken: string | null = store.get()
let apiUser: SessionUser | null = null
let tangemSimulated: boolean | null = null

const CODE_MAP: Record<string, ApiError['code']> = {
  unauthorized: 'unauthenticated',
  forbidden: 'forbidden',
  not_found: 'not_found',
  invalid_state: 'conflict',
  validation_failed: 'validation',
  tangem_not_connected: 'tangem_unavailable',
}

async function http<T>(path: string, init: RequestInit = {}): Promise<T> {
  const headers: Record<string, string> = { Accept: 'application/json' }
  if (init.body) headers['Content-Type'] = 'application/json'
  if (apiToken) headers.Authorization = `Bearer ${apiToken}`
  let res: Response
  try {
    res = await fetch(`${API_BASE}${path}`, { ...init, headers })
  } catch {
    throw new ApiError(503, 'not_connected', 'No hay conexión con el servidor. Revisa que el API esté en marcha.')
  }
  if (res.ok) return (await res.json()) as T
  const body = (await res.json().catch(() => ({}))) as BError
  const code = CODE_MAP[body.error?.code ?? ''] ?? 'not_connected'
  const fields = body.error?.fields?.length
    ? Object.fromEntries(body.error.fields.map((f) => [f.field, f.message]))
    : undefined
  throw new ApiError(res.status, code, body.error?.message ?? `El servidor respondió ${res.status}.`, fields)
}

function mapEventType(e: BEvent): OrderEvent['type'] {
  switch (e.type) {
    case 'order_created': return 'created'
    case 'order_blocked': return 'blocked'
    case 'order_rejected': return 'rejected'
    case 'review_read_only': return e.integrationMode === 'simulated' ? 'review_simulated' : 'review_failed'
    default: return e.type as OrderEvent['type']
  }
}

function actorFor(type: OrderEvent['type']): string | null {
  if (type === 'created') return ROLE_LABEL.accountant
  if (type === 'rejected' || type === 'review_started') return ROLE_LABEL.owner
  return null // eventos del servidor o de Tangem
}

function toEvent(e: BEvent): OrderEvent {
  const type = mapEventType(e)
  return {
    id: e.id,
    type,
    reason: e.reason,
    createdAt: e.createdAt,
    actorName: actorFor(type),
    integrationReference: e.integrationReference,
    simulated: e.integrationMode === 'simulated',
  }
}

function toSummary_(o: BOrder, events?: OrderEvent[]): OrderSummary {
  const simFromEvents = events?.some((e) => e.type === 'review_requested' && e.simulated)
  return {
    id: o.id,
    supplierName: o.supplier.name,
    amount: o.amount,
    asset: o.asset,
    network: o.network,
    status: o.status,
    createdAt: o.createdAt,
    createdByName: ROLE_LABEL.accountant,
    concept: 'Orden de pago a proveedor',
    reviewSimulated: o.status === 'review_requested' && (simFromEvents ?? tangemSimulated === true),
  }
}

function toDetail(o: BOrder): OrderDetail {
  const events = (o.events ?? []).map(toEvent)
  return {
    ...toSummary_(o, events),
    registeredDestination: o.registeredDestinationSnapshot,
    requestedDestination: o.requestedDestination,
    reason: o.reason,
    events,
  }
}

async function loadTangemMode(): Promise<void> {
  if (tangemSimulated !== null) return
  try {
    const s = await http<{ status: string }>('/api/integration/tangem')
    tangemSimulated = s.status === 'simulated'
  } catch {
    tangemSimulated = null
  }
}

async function whoAmI(): Promise<SessionUser> {
  const me = await http<{ role: Role }>('/api/me')
  return { id: me.role, name: COMPANY, role: me.role, companyName: COMPANY }
}

const apiMode: typeof mockApi = {
  async getSession() {
    if (!apiToken) return null
    try {
      apiUser = await whoAmI()
      await loadTangemMode()
      return apiUser
    } catch (e) {
      if (e instanceof ApiError && e.status === 401) { apiToken = null; store.set(null) }
      return null
    }
  },

  // En modo API el rol no se elige: lo define el token. El parámetro se conserva por compatibilidad.
  async login(_role: Role, code: string) {
    apiToken = code.trim()
    try {
      apiUser = await whoAmI()
    } catch (e) {
      apiToken = null
      if (e instanceof ApiError && e.status === 401) {
        throw new ApiError(401, 'unauthenticated', 'Código de acceso incorrecto.', { code: 'Revisa el código que te dio el equipo.' })
      }
      throw e
    }
    store.set(apiToken)
    await loadTangemMode()
    return apiUser
  },

  async logout() {
    apiToken = null
    apiUser = null
    store.set(null)
  },

  async listSuppliers() {
    const r = await http<{ items: Supplier[] }>('/api/suppliers')
    return r.items.map(({ id, name, network, asset }) => ({ id, name, network, asset }))
  },

  async listOrders() {
    const r = await http<{ items: BOrder[] }>('/api/orders')
    return r.items.map((o) => toSummary_(o)).sort((a, b) => b.createdAt.localeCompare(a.createdAt))
  },

  async getOrder(id: string) {
    return toDetail(await http<BOrder>(`/api/orders/${encodeURIComponent(id)}`))
  },

  async createOrder(input: CreateOrderInput) {
    return toDetail(await http<BOrder>('/api/orders', { method: 'POST', body: JSON.stringify(input) }))
  },

  async rejectOrder(id: string, reason: string) {
    return toDetail(await http<BOrder>(`/api/orders/${encodeURIComponent(id)}/reject`, {
      method: 'POST', body: JSON.stringify({ reason }),
    }))
  },

  async requestReview(id: string) {
    const r = await http<{ order: BOrder }>(`/api/orders/${encodeURIComponent(id)}/review`, { method: 'POST' })
    // El detalle trae el historial; se vuelve a leer para tener los eventos completos.
    return r.order.events ? toDetail(r.order) : toDetail(await http<BOrder>(`/api/orders/${encodeURIComponent(id)}`))
  },
}

const persistentMock: typeof mockApi = {
  ...mockApi,
  login: async (...a) => { try { return await mockApi.login(...a) } finally { saveDemo() } },
  logout: async () => { try { return await mockApi.logout() } finally { saveDemo() } },
  createOrder: async (...a) => { try { return await mockApi.createOrder(...a) } finally { saveDemo() } },
  rejectOrder: async (...a) => { try { return await mockApi.rejectOrder(...a) } finally { saveDemo() } },
  requestReview: async (...a) => { try { return await mockApi.requestReview(...a) } finally { saveDemo() } },
}

export const api: typeof mockApi = IS_MOCK ? persistentMock : apiMode

export { ALTERED_DESTINATION, REGISTERED_DESTINATION }
