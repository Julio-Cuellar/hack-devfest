import { Fragment, type ReactNode } from "react";
import { Icon } from "./Icon";
import { Badge } from "./Basics";
import type { Check, CheckResult, TangemConnection, TimelineEvent, Tone } from "./types";

/* ==========================================================================
   AddressCompare — comparación carácter por carácter.
   Pieza distintiva de la marca. Solo presenta: la decisión de bloquear
   la toma el backend; este componente nunca valida ni autoriza nada.
   ========================================================================== */
export interface AddressCompareProps {
  registered: string;
  requested: string;
  /** Estado que ya decidió el backend. Controla color y mensaje. */
  state: "blocked" | "validated";
  /** Tamaño de cada grupo visual. 4 para direcciones 0x, 3 o 6 para CLABE. */
  groupSize?: number;
  /** Prefijo que se muestra atenuado y no se compara, p. ej. "0x". */
  prefix?: string;
  /** Mensaje bajo la comparación. Si se omite se genera uno. */
  summary?: ReactNode;
  /** Etiquetas apiladas sobre el valor (contenedores angostos). */
  stacked?: boolean;
  /** Ignorar mayúsculas/minúsculas (true para direcciones EVM con checksum). */
  caseInsensitive?: boolean;
}

export function countDifferences(a: string, b: string, caseInsensitive = true) {
  const len = Math.max(a.length, b.length);
  let n = 0;
  for (let i = 0; i < len; i++) {
    const x = a[i] ?? "", y = b[i] ?? "";
    if (caseInsensitive ? x.toLowerCase() !== y.toLowerCase() : x !== y) n++;
  }
  return n;
}

function AddressRow({ value, other, prefix, groupSize, markDiffs, state, caseInsensitive }: {
  value: string; other: string; prefix: string; groupSize: number; markDiffs: boolean; state: "blocked" | "validated"; caseInsensitive: boolean;
}) {
  const body = value.startsWith(prefix) ? value.slice(prefix.length) : value;
  const otherBody = other.startsWith(prefix) ? other.slice(prefix.length) : other;
  const groups: ReactNode[] = [];
  for (let i = 0; i < body.length; i += groupSize) {
    let groupDiff = false;
    const chars: ReactNode[] = [];
    for (let j = i; j < Math.min(i + groupSize, body.length); j++) {
      const a = body[j], b = otherBody[j] ?? "";
      const diff = markDiffs && (caseInsensitive ? a.toLowerCase() !== b.toLowerCase() : a !== b);
      if (diff) groupDiff = true;
      chars.push(<span key={j} className={diff ? "bp-compare__char bp-compare__char--diff" : "bp-compare__char"}>{a}</span>);
    }
    const tone = groupDiff ? " bp-compare__group--diff" : state === "validated" ? " bp-compare__group--match" : "";
    groups.push(
      <span key={i} className={`bp-compare__group${tone}`}>
        {i === 0 && prefix && <span className="bp-compare__char bp-muted">{prefix}</span>}
        {chars}
      </span>,
    );
  }
  return <span className="bp-compare__value" aria-hidden="true">{groups}</span>;
}

export function AddressCompare({ registered, requested, state, groupSize = 4, prefix = "0x", summary, stacked, caseInsensitive = true }: AddressCompareProps) {
  const total = Math.max(registered.length, requested.length) - prefix.length;
  const diffs = countDifferences(registered, requested, caseInsensitive);
  const auto = state === "blocked"
    ? <><strong>{diffs} de {total} caracteres no coinciden.</strong> El destino solicitado no es el registrado.</>
    : <><strong>Los {total} caracteres coinciden.</strong> Es el mismo destino que se verificó al registrar al proveedor.</>;
  return (
    <div className={`bp-compare bp-compare--${state}${stacked ? " bp-compare--stacked" : ""}`}>
      <div className="bp-compare__row">
        <span className="bp-compare__label"><strong>Registrado</strong>Del proveedor</span>
        <span className="bp-sr-only">Destino registrado: {registered}</span>
        <AddressRow value={registered} other={requested} prefix={prefix} groupSize={groupSize} markDiffs={false} state={state} caseInsensitive={caseInsensitive} />
      </div>
      <div className="bp-compare__row">
        <span className="bp-compare__label"><strong>Solicitado</strong>En este pago</span>
        <span className="bp-sr-only">Destino solicitado: {requested}</span>
        <AddressRow value={requested} other={registered} prefix={prefix} groupSize={groupSize} markDiffs state={state} caseInsensitive={caseInsensitive} />
      </div>
      <p className="bp-compare__summary">
        <Icon name={state === "blocked" ? "alertas" : "validado"} size={18} />
        <span>{summary ?? auto}</span>
      </p>
    </div>
  );
}

/* ---------------- Encabezado de estado del pago ---------------- */
export interface PaymentStatusHeaderProps {
  state: "blocked" | "validated";
  title: string;
  description: ReactNode;
  meta?: ReactNode;
}
export function PaymentStatusHeader({ state, title, description, meta }: PaymentStatusHeaderProps) {
  return (
    <section className={`bp-status-head bp-status-head--${state}`} role={state === "blocked" ? "alert" : "status"}>
      <div className="bp-status-head__icon"><Icon name={state === "blocked" ? "bloqueado" : "validado"} size={24} /></div>
      <div>
        <h2 className="bp-status-head__title">{title}</h2>
        <p className="bp-status-head__text">{description}</p>
      </div>
      {meta && <div className="bp-status-head__meta">{meta}</div>}
    </section>
  );
}

/* ---------------- Pasos del pago ---------------- */
export type StepState = "done" | "current" | "blocked" | "todo";
export interface Step { label: string; state: StepState }

/** Secuencia fija recomendada. "Envío" solo pasa a done con confirmación real del backend. */
export const PAYMENT_STEPS = ["Solicitud recibida", "Validación de destino", "Autorización humana", "Firma en Tangem", "Envío"] as const;

export function PaymentSteps({ steps }: { steps: Step[] }) {
  return (
    <ol className="bp-steps" aria-label="Avance del pago">
      {steps.map((s) => (
        <li key={s.label} className={s.state === "todo" ? undefined : `bp-steps__${s.state}`} aria-current={s.state === "current" ? "step" : undefined}>
          {s.label}
          {s.state === "blocked" && <span className="bp-sr-only"> (bloqueado)</span>}
          {s.state === "done" && <span className="bp-sr-only"> (completado)</span>}
        </li>
      ))}
    </ol>
  );
}

/* ---------------- Verificaciones ---------------- */
const CHECK_ICON = { ok: "validado", fail: "bloqueado", waiting: "pendiente" } as const;
const CHECK_LABEL: Record<CheckResult, string> = { ok: "Correcto", fail: "Falló", waiting: "Pendiente" };

export function VerificationList({ checks }: { checks: Check[] }) {
  return (
    <ul className="bp-checks">
      {checks.map((c) => (
        <li key={c.id} className={`bp-checks__${c.result}`}>
          <Icon name={CHECK_ICON[c.result]} />
          <span>
            <span className="bp-checks__title">{c.title}</span>
            {c.detail && <span className="bp-checks__detail">{c.detail}</span>}
          </span>
          <span className="bp-checks__result">{c.resultLabel ?? CHECK_LABEL[c.result]}</span>
        </li>
      ))}
    </ul>
  );
}

/* ---------------- Historial de eventos ---------------- */
const DOT: Partial<Record<Tone, string>> = { error: "error", success: "success", warning: "warning", info: "info" };

export function EventTimeline({ events, emptyText = "Aún no hay eventos registrados." }: { events: TimelineEvent[]; emptyText?: string }) {
  if (!events.length) return <p className="bp-caption" style={{ margin: 0 }}>{emptyText}</p>;
  return (
    <ol className="bp-timeline">
      {events.map((e) => (
        <li key={e.id}>
          <span className="bp-timeline__time">{e.time}</span>
          <span className={`bp-timeline__dot${e.tone && DOT[e.tone] ? ` bp-timeline__dot--${DOT[e.tone]}` : ""}`} aria-hidden="true" />
          <div>
            <p className="bp-timeline__title">{e.title}</p>
            {e.meta && <p className="bp-timeline__meta">{e.meta}</p>}
          </div>
        </li>
      ))}
    </ol>
  );
}

/* ---------------- Detalle clave-valor ---------------- */
export function KeyValueList({ items }: { items: Array<{ label: string; value: ReactNode }> }) {
  return (
    <dl className="bp-kv">
      {items.map((i) => (
        <Fragment key={i.label}>
          <dt>{i.label}</dt>
          <dd>{i.value}</dd>
        </Fragment>
      ))}
    </dl>
  );
}

/* ---------------- Estado de Tangem ---------------- */
const TANGEM_TEXT: Record<TangemConnection, { dot: "on" | "warn" | "off"; text: string }> = {
  connected: { dot: "on", text: "Conectada" },
  demo: { dot: "warn", text: "Conexión simulada" },
  disconnected: { dot: "off", text: "No detectada" },
};

export interface TangemStatusProps {
  connection: TangemConnection;
  /** Estado de la firma de ESTE pago, si aplica. Nunca "firmado" sin confirmación del backend. */
  signature?: "not-requested" | "unavailable" | "waiting-card" | "signed";
  compact?: boolean;
}
const SIGNATURE_TEXT = { "not-requested": "No solicitada", unavailable: "No disponible", "waiting-card": "Esperando tarjeta", signed: "Firmada" } as const;

export function TangemStatus({ connection, signature, compact }: TangemStatusProps) {
  const c = TANGEM_TEXT[connection];
  const device = (
    <div className="bp-device">
      <div className="bp-device__card" aria-hidden="true" />
      <div>
        <p className="bp-device__name">{compact ? "Tangem" : "Tarjeta Tangem"}</p>
        <p className="bp-device__state"><span className={`bp-dot bp-dot--${c.dot}`} aria-hidden="true" />{connection === "demo" && compact ? "Modo demostración" : c.text}</p>
      </div>
    </div>
  );
  if (compact) return device;
  return (
    <div style={{ display: "grid", gap: 12 }}>
      {connection === "demo" && <div><Badge tone="pending">Demostración</Badge></div>}
      {device}
      {signature && (
        <VerificationList checks={[{ id: "sig", title: "Firma", result: signature === "signed" ? "ok" : "waiting", resultLabel: SIGNATURE_TEXT[signature] }]} />
      )}
      {connection !== "connected" && (
        <p className="bp-caption" style={{ margin: 0 }}>
          {connection === "demo" ? "En modo demostración no se firman ni envían fondos reales." : "Conecta la tarjeta para habilitar la firma después de la autorización humana."}
        </p>
      )}
    </div>
  );
}

/* ---------------- Resumen antes de autorizar (v1.1) ----------------
   Repite importe, destinatario y destino junto al botón de acción para
   que quien autoriza no tenga que desplazarse para verificar. */
export interface PaymentSummaryProps {
  amount: ReactNode;
  payee: string;
  destination: string;
  /** Caracteres visibles al inicio y al final del destino. */
  edge?: number;
  matches: boolean;
}
export function shortDestination(value: string, edge = 4, prefix = "0x") {
  const body = value.startsWith(prefix) ? value.slice(prefix.length) : value;
  if (body.length <= edge * 2 + 1) return value;
  return `${value.startsWith(prefix) ? prefix : ""}${body.slice(0, edge)}…${body.slice(-edge)}`;
}
export function PaymentSummary({ amount, payee, destination, edge = 4, matches }: PaymentSummaryProps) {
  return (
    <dl className="bp-auth-summary">
      <dt>Importe</dt><dd>{amount}</dd>
      <dt>Para</dt><dd>{payee}</dd>
      <dt>Destino</dt>
      <dd>
        <span className="bp-mono" title={destination}>{shortDestination(destination, edge)}</span>
        <Badge tone={matches ? "validated" : "blocked"} icon={matches ? "check" : "bloqueado"}>{matches ? "Coincide" : "No coincide"}</Badge>
      </dd>
    </dl>
  );
}
