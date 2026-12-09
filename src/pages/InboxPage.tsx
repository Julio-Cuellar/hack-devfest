import { useCallback, useEffect, useState } from 'react'
import { api } from '../api/client'
import { Icon } from '../design/components/Icon'
import { Alert, Amount, Button, Skeleton, StatusBadge, formatDate } from '../components/ui'
import { href } from '../router'
import { useSession } from '../session'
import { ApiError, type OrderSummary } from '../types.provisional'

export function InboxPage() {
  const { user } = useSession()
  const [orders, setOrders] = useState<OrderSummary[] | null>(null)
  const [error, setError] = useState<string | null>(null)

  const load = useCallback(async () => {
    setError(null)
    try {
      setOrders(await api.listOrders())
    } catch (e) {
      setError(e instanceof ApiError ? e.message : 'No pudimos conectar con el servidor. Revisa tu conexión.')
    }
  }, [])

  useEffect(() => {
    void load()
  }, [load])

  const isAccountant = user?.role === 'accountant'
  const counts = {
    blocked: orders?.filter((o) => o.status === 'blocked').length ?? 0,
    pending: orders?.filter((o) => o.status === 'pending').length ?? 0,
  }
  // La acción dice qué se hace en esa fila: ver el motivo, revisar (dueño) o abrir el detalle.
  const actionLabel = (o: OrderSummary) =>
    o.status === 'blocked' ? 'Ver motivo' : o.status === 'pending' && !isAccountant ? 'Revisar' : 'Ver detalle'

  return (
    <>
      <div className="title-row">
        <h1 className="bp-h1" tabIndex={-1} data-main-heading>
          Bandeja de órdenes
        </h1>
        {isAccountant ? (
          <a className="bp-btn bp-btn--primary" href={href.new}>
            Nueva orden
          </a>
        ) : null}
      </div>
      <p className="lead">
        {isAccountant ? 'Tus órdenes de pago capturadas.' : `Órdenes de la empresa: ${user?.companyName ?? '—'}`}
      </p>

      {error ? (
        <>
          <Alert kind="error" title="No pudimos cargar las órdenes" live>
            {error}
          </Alert>
          <div className="actions">
            <Button variant="secondary" onClick={() => void load()}>
              Reintentar
            </Button>
          </div>
        </>
      ) : null}

      {!orders && !error ? (
        <>
          <p className="bp-sr-only" role="status">
            Cargando órdenes…
          </p>
          <Skeleton lines={4} />
        </>
      ) : null}

      {orders && orders.length === 0 ? (
        <Alert kind="info" title="Todavía no hay órdenes">
          {isAccountant ? 'Captura la primera con «Nueva orden».' : 'Cuando el contador capture una orden aparecerá aquí.'}
        </Alert>
      ) : null}

      {orders && orders.length > 0 ? (
        <p className="summary-line" aria-live="polite">
          <strong>{orders.length}</strong> {orders.length === 1 ? 'orden' : 'órdenes'}
          {counts.blocked > 0 ? <> · <span className="summary-line__blocked">{counts.blocked} {counts.blocked === 1 ? 'bloqueada' : 'bloqueadas'}</span></> : null}
          {counts.pending > 0 ? <> · {counts.pending} {counts.pending === 1 ? 'pendiente' : 'pendientes'}</> : null}
        </p>
      ) : null}

      {orders && orders.length > 0 ? (
        <div className="bp-panel table-panel">
          <table className="bp-table bp-table--stack">
            <caption className="bp-sr-only">Órdenes de pago, de la más reciente a la más antigua</caption>
            <thead>
              <tr>
                <th scope="col">Proveedor</th>
                <th scope="col" className="bp-num">
                  Importe
                </th>
                <th scope="col">Estado</th>
                <th scope="col">Fecha</th>
                <th scope="col">
                  <span className="bp-sr-only">Detalle</span>
                </th>
              </tr>
            </thead>
            <tbody>
              {orders.map((o) => (
                <tr key={o.id} className={o.status === 'blocked' ? 'bp-row--blocked' : undefined}>
                  <td>
                    <span className="bp-table__primary">{o.supplierName}</span>
                    <span className="bp-table__secondary">Capturó {o.createdByName}</span>
                  </td>
                  <td className="bp-num">
                    <span className="bp-mono">{o.amount}</span> <span className="muted">{o.asset}</span>
                  </td>
                  <td className="status-cell">
                    <StatusBadge status={o.status} simulated={o.reviewSimulated} />
                  </td>
                  <td data-hide-sm>{formatDate(o.createdAt)}</td>
                  <td className="link-cell">
                    <a className="bp-table__link" href={href.detail(o.id)}>
                      {actionLabel(o)}
                      <span className="bp-sr-only">
                        {' '}
                        de la orden de {o.supplierName} por {o.amount} {o.asset}, creada el {formatDate(o.createdAt)}, estado {STATUS_TEXT[o.status]}{o.reviewSimulated && o.status === 'review_requested' ? ' (simulación)' : ''}
                      </span>
                      <Icon name="chevron" size={16} />
                    </a>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ) : null}
    </>
  )
}

const STATUS_TEXT: Record<OrderSummary['status'], string> = {
  pending: 'pendiente',
  blocked: 'bloqueada',
  rejected: 'rechazada',
  review_in_progress: 'solicitud en curso',
  review_requested: 'revisión solicitada',
  review_unconfirmed: 'sin confirmar',
}
