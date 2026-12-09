// Piezas de la app construidas sobre el paquete de diseño (src/design). Solo presentación.
import type { ButtonHTMLAttributes, ReactNode } from 'react'
import { Badge } from '../design/components/Basics'
import { Icon, type IconName } from '../design/components/Icon'
import type { OrderStatus } from '../types.provisional'

type BadgeTone = 'blocked' | 'validated' | 'pending' | 'info' | 'neutral'

// Estado = icono + palabra + color; nunca solo color. Vocabulario propio de la app (SPEC-001).
export const STATUS_META: Record<OrderStatus, { label: string; tone: BadgeTone; icon: IconName }> = {
  pending: { label: 'Pendiente', tone: 'pending', icon: 'pendiente' },
  blocked: { label: 'Bloqueada', tone: 'blocked', icon: 'bloqueado' },
  rejected: { label: 'Rechazada', tone: 'neutral', icon: 'cerrar' },
  review_in_progress: { label: 'Solicitud en curso', tone: 'info', icon: 'pendiente' },
  review_requested: { label: 'Revisión solicitada', tone: 'validated', icon: 'validado' },
  review_unconfirmed: { label: 'Sin confirmar', tone: 'pending', icon: 'alertas' },
}

export function StatusBadge({ status, simulated = false }: { status: OrderStatus; simulated?: boolean }) {
  const m = STATUS_META[status]
  // Una revisión «solicitada» por simulación nunca se muestra como confirmación de Tangem.
  const isSim = simulated && status === 'review_requested'
  return (
    <Badge tone={isSim ? 'info' : m.tone} icon={isSim ? 'info' : m.icon}>
      {isSim ? 'Revisión solicitada (simulación)' : m.label}
    </Badge>
  )
}

export function DemoChip() {
  return <Badge tone="neutral">Demo</Badge>
}

type AlertKind = 'info' | 'error' | 'blocked' | 'warning' | 'success' | 'simulation'

const ALERT_TONE: Record<AlertKind, 'error' | 'success' | 'warning' | 'info'> = {
  info: 'info',
  error: 'error',
  blocked: 'error',
  warning: 'warning',
  success: 'success',
  simulation: 'info',
}
const ALERT_ICON: Record<AlertKind, IconName> = {
  info: 'info',
  error: 'alertas',
  blocked: 'bloqueado',
  warning: 'alertas',
  success: 'validado',
  simulation: 'info',
}

export function Alert({
  kind,
  title,
  children,
  live = false,
}: {
  kind: AlertKind
  title: string
  children?: ReactNode
  live?: boolean
}) {
  return (
    <div
      className={`bp-alert bp-alert--${ALERT_TONE[kind]}${kind === 'simulation' ? ' alert-simulation' : ''}`}
      role={live ? 'alert' : 'status'}
    >
      <Icon name={ALERT_ICON[kind]} />
      <div>
        <p className="bp-alert__title">{title}</p>
        {children ? <div className="bp-alert__body">{children}</div> : null}
      </div>
    </div>
  )
}

export function Button({
  variant = 'primary',
  busy = false,
  block = false,
  className,
  children,
  disabled,
  ...rest
}: ButtonHTMLAttributes<HTMLButtonElement> & {
  variant?: 'primary' | 'secondary' | 'danger'
  busy?: boolean
  block?: boolean
}) {
  return (
    <button
      {...rest}
      className={`bp-btn bp-btn--${variant}${block ? ' bp-btn--block' : ''}${className ? ` ${className}` : ''}`}
      disabled={disabled || busy}
      aria-busy={busy || undefined}
    >
      {busy ? <span className="bp-spinner" aria-hidden="true" /> : null}
      {children}
    </button>
  )
}

export function FieldError({ id, children }: { id: string; children: ReactNode }) {
  return (
    <p id={id} className="bp-field__error" role="alert">
      <Icon name="alertas" size={14} />
      {children}
    </p>
  )
}

export function Skeleton({ lines = 3 }: { lines?: number }) {
  return (
    <div className="skeleton" aria-hidden="true">
      {Array.from({ length: lines }, (_, i) => (
        <span key={i} className="bp-skeleton" style={{ height: 20 }} />
      ))}
    </div>
  )
}

export function formatDate(iso: string): string {
  return new Intl.DateTimeFormat('es-MX', { dateStyle: 'medium', timeStyle: 'short' }).format(new Date(iso))
}

export function formatTime(iso: string): string {
  return new Intl.DateTimeFormat('es-MX', { hour: '2-digit', minute: '2-digit', hour12: false }).format(new Date(iso))
}

export function formatAmount(amount: string): string {
  const [int = '0', dec = '00'] = amount.split('.')
  return `${int.replace(/\B(?=(\d{3})+(?!\d))/g, ',')}.${dec}`
}

export function Amount({ amount, asset }: { amount: string; asset: string }) {
  return (
    <span>
      <span className="bp-amount">{formatAmount(amount)}</span>
      <span className="bp-amount__currency">{asset}</span>
    </span>
  )
}

/** Texto que acompaña al resaltado: posición del primer carácter alterado (tras «0x»), para no depender del color. */
export function DiffNote({ registered, requested }: { registered: string; requested: string }) {
  const reg = registered.replace(/^0x/i, '')
  const req = requested.replace(/^0x/i, '')
  const at = [...reg].findIndex((c, i) => c.toLowerCase() !== (req[i] ?? '').toLowerCase())
  if (at < 0) return null
  return (
    <p className="diff-note">
      Carácter alterado: posición {at + 1} de {reg.length}. Registrado <code>{reg[at]}</code>, solicitado <code>{req[at] ?? '∅'}</code>.
    </p>
  )
}
