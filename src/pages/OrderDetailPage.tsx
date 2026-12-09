import { useCallback, useEffect, useRef, useState, type FormEvent } from 'react'
import { api } from '../api/client'
import { Badge, Panel } from '../design/components/Basics'
import { AddressCompare, EventTimeline, PaymentStatusHeader, PaymentSummary, countDifferences } from '../design/components/Payment'
import type { TimelineEvent, Tone } from '../design/components/types'
import { Alert, Amount, Button, DiffNote, FieldError, Skeleton, StatusBadge, formatDate, formatTime } from '../components/ui'
import { href } from '../router'
import { useSession } from '../session'
import { ApiError, type EventType, type OrderDetail } from '../types.provisional'

function describe(err: unknown): string {
  return err instanceof ApiError ? err.message : 'No pudimos conectar con el servidor. Revisa tu conexión e inténtalo otra vez.'
}

const EVENT_TITLE: Record<EventType, string> = {
  created: 'Orden capturada',
  blocked: 'Orden bloqueada por el servidor',
  rejected: 'Orden rechazada',
  review_started: 'Solicitud de revisión iniciada',
  review_requested: 'Revisión solicitada (confirmada por Tangem)',
  // Si el evento es simulado se usa SIM_REQUESTED_TITLE; nunca se atribuye a Tangem.

  review_failed: 'Tangem no creó la solicitud',
  review_unconfirmed: 'Resultado sin confirmar',
  review_unavailable: 'Tangem pendiente de conexión',
  review_simulated: 'SIMULACIÓN · no es confirmación de Tangem',
}

const SIM_REQUESTED_TITLE = 'SIMULACIÓN · Revisión solicitada (no es confirmación de Tangem)'

const EVENT_TONE: Partial<Record<EventType, Tone>> = {
  blocked: 'error',
  rejected: 'error',
  review_failed: 'error',
  review_requested: 'success',
  review_unconfirmed: 'warning',
  review_unavailable: 'warning',
  review_simulated: 'info',
}

function toTimeline(order: OrderDetail): TimelineEvent[] {
  return order.events.map((e) => {
    const parts = [formatDate(e.createdAt), e.actorName ?? 'Servidor']
    if (e.reason) parts.push(e.reason)
    if (e.integrationReference) parts.push(`Referencia ${e.integrationReference}`)
    const simRequested = e.type === 'review_requested' && e.simulated
    return {
      id: e.id,
      time: formatTime(e.createdAt),
      title: simRequested ? SIM_REQUESTED_TITLE : EVENT_TITLE[e.type],
      meta: parts.join(' · '),
      tone: simRequested ? ('info' as Tone) : EVENT_TONE[e.type],
    }
  })
}

// El aviso sale del último evento, así sobrevive a recargar la página.
function LastEventNotice({ order }: { order: OrderDetail }) {
  const last = order.events[order.events.length - 1]
  if (!last) return null
  switch (last.type) {
    case 'review_requested':
      if (last.simulated) {
        return (
          <Alert kind="simulation" title="Revisión solicitada (simulación)">
            Resultado de ejemplo: no es confirmación de Tangem y no existe ninguna solicitud en la app de Tangem. Referencia{' '}
            <code>{last.integrationReference ?? 's/n'}</code>. El recorrido se detuvo antes de firmar o enviar fondos.
          </Alert>
        )
      }
      return (
        <Alert kind="success" title="Revisión solicitada en Tangem">
          Referencia <code>{last.integrationReference ?? 's/n'}</code>. El recorrido se detuvo antes de firmar o enviar fondos.
        </Alert>
      )
    case 'review_unavailable':
      return (
        <Alert kind="warning" title="Tangem pendiente de conexión">
          No se creó ninguna solicitud. La orden sigue pendiente; puedes volver a intentarlo cuando haya conexión.
        </Alert>
      )
    case 'review_failed':
      return (
        <Alert kind="error" title="Tangem no creó la solicitud">
          {last.reason ?? 'La orden vuelve a pendiente.'}
        </Alert>
      )
    case 'review_unconfirmed':
      return (
        <Alert kind="warning" title="Resultado sin confirmar">
          No sabemos si Tangem creó la solicitud. No se habilita otro intento hasta que una persona lo verifique en la app de Tangem.
        </Alert>
      )
    case 'review_simulated':
      return (
        <Alert kind="simulation" title="SIMULACIÓN · no es confirmación de Tangem">
          Resultado de prueba de la interfaz. La orden sigue pendiente.
        </Alert>
      )
    default:
      return null
  }
}

export function OrderDetailPage({ id }: { id: string }) {
  const { user } = useSession()
  const [order, setOrder] = useState<OrderDetail | null>(null)
  const [loadError, setLoadError] = useState<string | null>(null)
  const [actionError, setActionError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)
  const [rejecting, setRejecting] = useState(false)
  const [rejectReason, setRejectReason] = useState('')
  const [rejectFieldError, setRejectFieldError] = useState<string | null>(null)
  const inFlight = useRef(false) // evita doble clic antes de que React pinte el estado ocupado

  const load = useCallback(async () => {
    setLoadError(null)
    try {
      setOrder(await api.getOrder(id))
    } catch (e) {
      setLoadError(describe(e))
    }
  }, [id])

  useEffect(() => {
    setOrder(null)
    void load()
  }, [load])

  // El título de «Cargando» se sustituye por el real y el foco se perdía en <body>:
  // al cargar (o fallar) se devuelve al título. Se ata al id para no robar el foco al refrescar.
  useEffect(() => {
    if (order || loadError) document.querySelector<HTMLElement>('[data-main-heading]')?.focus({ preventScroll: true })
  }, [order?.id, loadError]) // eslint-disable-line react-hooks/exhaustive-deps

  // Mientras hay una solicitud en curso, consulta el estado real.
  useEffect(() => {
    if (order?.status !== 'review_in_progress' || inFlight.current) return
    const t = setInterval(() => void load(), 2000)
    return () => clearInterval(t)
  }, [order?.status, load])

  const requestReview = async () => {
    if (inFlight.current) return
    inFlight.current = true
    setBusy(true)
    setActionError(null)
    try {
      setOrder(await api.requestReview(id))
    } catch (e) {
      if (!(e instanceof ApiError && e.code === 'tangem_unavailable')) {
        // Sin conexión no es un error de la orden: el historial ya lo registró y el aviso sale de ahí.
        setActionError(describe(e))
      }
      await load()
    } finally {
      inFlight.current = false
      setBusy(false)
    }
  }

  const reject = async (ev: FormEvent) => {
    ev.preventDefault()
    if (inFlight.current) return
    inFlight.current = true
    setBusy(true)
    setActionError(null)
    setRejectFieldError(null)
    try {
      setOrder(await api.rejectOrder(id, rejectReason))
      setRejecting(false)
    } catch (e) {
      if (e instanceof ApiError && e.fields?.reason) setRejectFieldError(e.fields.reason)
      else setActionError(describe(e))
    } finally {
      inFlight.current = false
      setBusy(false)
    }
  }

  if (loadError) {
    return (
      <>
        <h1 className="bp-h1" tabIndex={-1} data-main-heading>
          Detalle de la orden
        </h1>
        <Alert kind="error" title="No pudimos cargar la orden" live>
          {loadError}
        </Alert>
        <div className="actions">
          <Button variant="secondary" onClick={() => void load()}>
            Reintentar
          </Button>
          <a className="bp-btn bp-btn--secondary" href={href.inbox}>
            Volver a la bandeja
          </a>
        </div>
      </>
    )
  }

  if (!order) {
    return (
      <>
        <h1 className="bp-h1" tabIndex={-1} data-main-heading>
          Detalle de la orden
        </h1>
        <p className="bp-sr-only" role="status">
          Cargando orden…
        </p>
        <Skeleton lines={5} />
      </>
    )
  }

  const isOwner = user?.role === 'owner'
  const isBlocked = order.status === 'blocked'
  const canAct = isOwner && order.status === 'pending' // el servidor decide; esto solo refleja la matriz de permisos
  // Solo presentación: el bloqueo lo decide el servidor (order.status). Esto resalta caracteres.
  const differences = countDifferences(order.registeredDestination, order.requestedDestination)
  const matches = differences === 0
  const compareState = isBlocked || !matches ? 'blocked' : 'validated'

  return (
    <>
      <p className="breadcrumb">
        <a href={href.inbox}>← Bandeja</a>
      </p>
      <header className="detail-head">
        <div className="detail-head__id">
          <h1 className="bp-h1" tabIndex={-1} data-main-heading>
            Orden de {order.supplierName}
          </h1>
          <p className="detail-head__concept">{order.concept}</p>
          <p className="detail-head__meta">
            {order.network} · Capturó {order.createdByName} · {formatDate(order.createdAt)}
          </p>
        </div>
        <div className="detail-head__figure">
          <span className="detail-head__amount">
            <Amount amount={order.amount} asset={order.asset} />
          </span>
          <StatusBadge status={order.status} simulated={order.reviewSimulated} />
        </div>
      </header>

      {/* Orden A: el motivo del bloqueo va primero */}
      {isBlocked ? (
        <PaymentStatusHeader
          state="blocked"
          title="Orden bloqueada"
          description={
            <>
              {order.reason} El servidor la bloqueó antes de contactar a Tangem.
            </>
          }
          meta={<span className="bp-caption">{formatDate(order.createdAt)}</span>}
        />
      ) : null}
      {order.status === 'rejected' ? (
        <Alert kind="info" title="Orden rechazada por el dueño">
          {order.reason}
        </Alert>
      ) : null}
      {order.status === 'review_in_progress' ? (
        <Alert kind="info" title="Solicitud en curso">
          Esperando la respuesta de Tangem. No repitas la solicitud.
        </Alert>
      ) : null}
      <LastEventNotice order={order} />
      {actionError ? (
        <Alert kind="error" title="No se pudo completar la acción" live>
          {actionError}
        </Alert>
      ) : null}

      <div className="bp-grid-2 detail-grid">
        <div className="bp-stack">
          <Panel
            title={compareState === 'blocked' ? 'Diferencia detectada en el destino' : 'Comparación de destinos'}
            priority={canAct ? 2 : 1}
            aside={
              <span className="compare-aside">
                {differences > 0 ? (
                  <Badge tone="blocked">
                    {differences} {differences === 1 ? 'diferencia' : 'diferencias'}
                  </Badge>
                ) : (
                  <Badge tone="validated" icon="check">
                    Coincide
                  </Badge>
                )}
              </span>
            }
          >
            <AddressCompare
              registered={order.registeredDestination}
              requested={order.requestedDestination}
              state={compareState}
              stacked
            />
            {differences > 0 ? <DiffNote registered={order.registeredDestination} requested={order.requestedDestination} /> : null}
          </Panel>
        </div>

        <div className="bp-stack">
          {canAct ? (
            <Panel title="Solicitar revisión" priority={1}>
              <PaymentSummary
                amount={<Amount amount={order.amount} asset={order.asset} />}
                payee={order.supplierName}
                destination={order.requestedDestination}
                matches={matches}
              />
              <div className="action-stack">
                <Button busy={busy && !rejecting} disabled={busy || rejecting} onClick={() => void requestReview()}>
                  {busy && !rejecting ? 'Solicitud en curso' : 'Solicitar revisión'}
                </Button>
                <Button variant="secondary" disabled={busy} onClick={() => setRejecting((v) => !v)} aria-expanded={rejecting}>
                  Rechazar
                </Button>
              </div>
              <p className="hint">La revisión se detiene antes de firmar o enviar fondos.</p>
              {rejecting ? (
                <form onSubmit={(e) => void reject(e)} noValidate className="reject-form">
                  <div className={`bp-field${rejectFieldError ? ' bp-field--error' : ''}`}>
                    <label className="bp-label" htmlFor="reject-reason">
                      Motivo del rechazo
                    </label>
                    <textarea
                      id="reject-reason"
                      className="bp-textarea"
                      rows={3}
                      value={rejectReason}
                      onChange={(e) => setRejectReason(e.target.value)}
                      aria-invalid={rejectFieldError ? true : undefined}
                      aria-describedby={rejectFieldError ? 'reject-reason-err' : undefined}
                    />
                    {rejectFieldError ? <FieldError id="reject-reason-err">{rejectFieldError}</FieldError> : null}
                  </div>
                  <Button variant="danger" type="submit" busy={busy}>
                    Confirmar rechazo
                  </Button>
                </form>
              ) : null}
            </Panel>
          ) : null}

          {!isOwner && order.status === 'pending' ? (
            <Panel title="Siguiente paso" priority={1}>
              <p style={{ margin: 0 }}>Solo el dueño puede solicitar revisión o rechazar esta orden.</p>
            </Panel>
          ) : null}

          <Panel title="Historial">
            <EventTimeline events={toTimeline(order)} />
          </Panel>
        </div>
      </div>
    </>
  )
}
