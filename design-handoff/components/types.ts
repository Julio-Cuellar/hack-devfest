/* Tipos visuales de Bóveda PyME. Son contratos de presentación, no del backend:
   adapta el mapeo desde la respuesta real de la API en el componente contenedor. */

/** Estado visual de un pago. "validated" NO significa ejecutado. */
export type PaymentStatus = "blocked" | "pending" | "validated";

export type Tone = "error" | "success" | "warning" | "info" | "neutral";

export const STATUS_META: Record<PaymentStatus, { label: string; tone: Tone; badge: "blocked" | "pending" | "validated" }> = {
  blocked: { label: "Bloqueado", tone: "error", badge: "blocked" },
  pending: { label: "En validación", tone: "warning", badge: "pending" },
  validated: { label: "Validado", tone: "success", badge: "validated" }, // mostrar junto a "Falta autorización"
};

/** Resultado de una verificación individual. "waiting" = aún no evaluada. */
export type CheckResult = "ok" | "fail" | "waiting";

export interface Check {
  id: string;
  title: string;
  detail?: string;
  result: CheckResult;
  /** Texto del resultado. Por defecto: Correcto / Falló / Pendiente. */
  resultLabel?: string;
}

export interface TimelineEvent {
  id: string;
  /** Hora ya formateada, p. ej. "13:58". */
  time: string;
  title: string;
  meta?: string;
  tone?: Tone;
}

/** Estado de la integración Tangem tal como debe verse en pantalla. */
export type TangemConnection = "connected" | "demo" | "disconnected";
