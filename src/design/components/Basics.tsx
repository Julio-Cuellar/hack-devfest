import { useId, type ButtonHTMLAttributes, type ReactNode } from "react";
import { Icon, type IconName } from "./Icon";
import { STATUS_META, type PaymentStatus, type Tone } from "./types";

const cx = (...c: Array<string | false | null | undefined>) => c.filter(Boolean).join(" ");

/* ---------------- Button ---------------- */
export interface ButtonProps extends ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: "primary" | "secondary" | "ghost" | "danger";
  size?: "sm" | "md" | "lg";
  block?: boolean;
  icon?: IconName;
  /** Muestra spinner, bloquea clics y anuncia "cargando". */
  loading?: boolean;
}

export function Button({ variant = "secondary", size = "md", block, icon, loading, disabled, children, className, onClick, ...rest }: ButtonProps) {
  // Se usa aria-disabled (no disabled) para que el botón siga siendo enfocable y su tooltip legible.
  const inactive = disabled || loading;
  return (
    <button
      type="button"
      {...rest}
      className={cx("bp-btn", `bp-btn--${variant}`, size !== "md" && `bp-btn--${size}`, block && "bp-btn--block", className)}
      aria-disabled={inactive || undefined}
      aria-busy={loading || undefined}
      onClick={inactive ? (e) => e.preventDefault() : onClick}
    >
      {loading ? <span className="bp-spinner" aria-hidden="true" /> : icon ? <Icon name={icon} /> : null}
      {children}
    </button>
  );
}

/* ---------------- Badge ---------------- */
export interface BadgeProps {
  tone?: "blocked" | "validated" | "pending" | "info" | "neutral";
  icon?: IconName;
  children: ReactNode;
}
export function Badge({ tone = "neutral", icon, children }: BadgeProps) {
  return (
    <span className={`bp-badge bp-badge--${tone}`}>
      {icon && <Icon name={icon} size={14} />}
      {children}
    </span>
  );
}

const STATUS_ICON: Record<PaymentStatus, IconName> = { blocked: "bloqueado", pending: "pendiente", validated: "validado" };

/** Badge con el vocabulario oficial de estados de pago. */
export function StatusBadge({ status }: { status: PaymentStatus }) {
  const m = STATUS_META[status];
  return <Badge tone={m.badge} icon={STATUS_ICON[status]}>{m.label}</Badge>;
}

/* ---------------- Alert ---------------- */
const ALERT_ICON: Record<Exclude<Tone, "neutral">, IconName> = { error: "alertas", success: "validado", warning: "alertas", info: "info" };

export interface AlertProps {
  tone: Exclude<Tone, "neutral">;
  title: string;
  children?: ReactNode;
}
export function Alert({ tone, title, children }: AlertProps) {
  return (
    <div className={`bp-alert bp-alert--${tone}`} role={tone === "error" ? "alert" : "status"}>
      <Icon name={ALERT_ICON[tone]} />
      <div>
        <p className="bp-alert__title">{title}</p>
        {children && <p className="bp-alert__body">{children}</p>}
      </div>
    </div>
  );
}

/* ---------------- Banda de datos ficticios ---------------- */
export function DemoBanner({ children = "Datos ficticios de demostración. Ningún pago de esta pantalla es real." }: { children?: ReactNode }) {
  return (
    <div className="bp-demo-banner" role="note">
      <Icon name="info" size={16} />
      {children}
    </div>
  );
}

/* ---------------- Panel ---------------- */
export interface PanelProps {
  title: string;
  /** Acción o badge alineado a la derecha del título. */
  aside?: ReactNode;
  footer?: ReactNode;
  children: ReactNode;
  /** Quita padding vertical del cuerpo (útil para listas con divisores). */
  flush?: boolean;
  id?: string;
  /** Orden en pantallas de una columna (<1024 px): 1 va primero, 2 después. */
  priority?: 1 | 2;
}
export function Panel({ title, aside, footer, children, flush, id, priority }: PanelProps) {
  const auto = useId();
  const hid = id ?? auto;
  return (
    <section className="bp-panel" aria-labelledby={hid} data-priority={priority}>
      <div className="bp-panel__head">
        <h2 className="bp-h2" id={hid}>{title}</h2>
        {aside}
      </div>
      <div className="bp-panel__body" style={flush ? { paddingTop: 4, paddingBottom: 4 } : undefined}>{children}</div>
      {footer && <div className="bp-panel__foot">{footer}</div>}
    </section>
  );
}

/* ---------------- Métricas ---------------- */
export interface Metric {
  label: string;
  value: ReactNode;
  hint?: string;
  tone: "blocked" | "pending" | "validated" | "neutral";
  href?: string;
  onClick?: () => void;
}
export function MetricStrip({ items, label = "Resumen de operaciones" }: { items: Metric[]; label?: string }) {
  return (
    <section className="bp-metrics" aria-label={label}>
      {items.map((m) => {
        const inner = (
          <>
            <p className="bp-metric__label"><span className="bp-metric__dot" aria-hidden="true" />{m.label}</p>
            <p className="bp-metric__value">{m.value}</p>
            {m.hint && <p className="bp-metric__hint">{m.hint}</p>}
          </>
        );
        const cls = `bp-metric bp-metric--${m.tone}`;
        return m.href ? (
          <a key={m.label} className={cls} href={m.href} onClick={m.onClick}>{inner}</a>
        ) : (
          <div key={m.label} className={cls}>{inner}</div>
        );
      })}
    </section>
  );
}

/* ---------------- Importe ---------------- */
export function Amount({ value, currency = "MXN", locale = "es-MX" }: { value: number; currency?: string; locale?: string }) {
  const n = new Intl.NumberFormat(locale, { style: "currency", currency, currencyDisplay: "narrowSymbol" }).format(value);
  return (
    <span>
      <span className="bp-amount">{n}</span>
      <span className="bp-amount__currency">{currency}</span>
    </span>
  );
}

/* ---------------- Feedback: spinner, skeleton, vacío ---------------- */
export function Spinner({ label = "Cargando" }: { label?: string }) {
  return (
    <span role="status" style={{ display: "inline-flex", alignItems: "center", gap: 8 }}>
      <span className="bp-spinner" aria-hidden="true" />
      <span className="bp-sr-only">{label}</span>
    </span>
  );
}

export function Skeleton({ width = "100%", height = 12 }: { width?: number | string; height?: number }) {
  return <span className="bp-skeleton" aria-hidden="true" style={{ display: "block", width, height }} />;
}

export interface EmptyStateProps {
  icon?: IconName;
  title: string;
  text?: string;
  action?: ReactNode;
}
export function EmptyState({ icon = "pagos", title, text, action }: EmptyStateProps) {
  return (
    <div className="bp-empty">
      <div className="bp-empty__icon"><Icon name={icon} /></div>
      <p className="bp-empty__title">{title}</p>
      {text && <p className="bp-empty__text">{text}</p>}
      {action}
    </div>
  );
}

/* ---------------- Tooltip ---------------- */
export function Tooltip({ id, content, children, block }: { id: string; content: string; children: ReactNode; block?: boolean }) {
  // El hijo enfocable debe incluir aria-describedby={id}.
  return (
    <span className="bp-tip" style={block ? { display: "block" } : undefined}>
      {children}
      <span className="bp-tip__bubble" role="tooltip" id={id}>{content}</span>
    </span>
  );
}

export { cx };
