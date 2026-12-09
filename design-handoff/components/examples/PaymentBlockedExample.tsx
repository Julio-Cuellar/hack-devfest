/* Ejemplo de composición del Escenario A (pago bloqueado) con datos ficticios.
   Sirve como referencia para cablear la pantalla real: reemplaza `demo` por
   la respuesta del backend. No contiene lógica de validación ni de pagos. */
import {
  Alert, AddressCompare, Amount, AppShell, Badge, Breadcrumbs, Button, EventTimeline, KeyValueList,
  PAYMENT_STEPS, Panel, PaymentStatusHeader, PaymentSteps, TangemStatus, Tooltip, VerificationList,
  type Check, type NavItem, type TimelineEvent,
} from "..";

const nav: NavItem[] = [
  { label: "Resumen", href: "/", icon: "resumen", mobile: true },
  { label: "Pagos", href: "/pagos", icon: "pagos", count: 2, countLabel: "2 bloqueados", mobile: true },
  { label: "Proveedores", href: "/proveedores", icon: "proveedores", mobile: true },
  { label: "Alertas de seguridad", href: "/alertas", icon: "alertas" },
  { label: "Historial de auditoría", href: "/auditoria", icon: "auditoria", mobile: true },
];
const settingsNav: NavItem[] = [
  { label: "Integración Tangem", href: "/tangem", icon: "tangem" },
  { label: "Ajustes", href: "/ajustes", icon: "ajustes" },
];

const demo = {
  id: "PAG-0142",
  supplier: "Papelera del Golfo S.A. de C.V. (ficticio)",
  amount: 48500,
  registered: "0x7A3f9C21e4B8d05F6a12C9e3b47D8a0E5c61F2b9",
  requested: "0x7A3f9C21e4B891bE0c7aD2f4e6081A3c5c61F2b9",
};

const checks: Check[] = [
  { id: "prov", title: "Proveedor registrado y activo", detail: "Alta el 14 oct 2026 por Ana Ruiz", result: "ok" },
  { id: "dest", title: "El destino coincide con el registrado", detail: "19 caracteres distintos", result: "fail" },
  { id: "lista", title: "El destino está en la lista autorizada", detail: "Destino nunca usado por esta empresa", result: "fail" },
];

const events: TimelineEvent[] = [
  { id: "1", time: "13:58", title: "Solicitud recibida", meta: "Luis Garza capturó PAG-0142" },
  { id: "2", time: "13:58", title: "Validación de destino falló", meta: "19 de 40 caracteres distintos", tone: "error" },
  { id: "3", time: "13:58", title: "Pago bloqueado automáticamente", meta: "Incidencia INC-0031 creada", tone: "error" },
];

export function PaymentBlockedExample() {
  return (
    <AppShell
      demo
      logoSrc="/design/assets/logos/logo-horizontal.svg"
      nav={nav}
      settingsNav={settingsNav}
      currentHref="/pagos"
      title={<Breadcrumbs items={[{ label: "Pagos", href: "/pagos" }]} current={demo.id} />}
      user={{ name: "Ana Ruiz", role: "administradora", initials: "AR" }}
      company="Empresa demo: Comercializadora Tamesí (ficticia)"
      sidebarFooter={<TangemStatus connection="demo" compact />}
    >
      <PaymentStatusHeader
        state="blocked"
        title="Pago bloqueado"
        description="El destino no coincide con el registrado para Papelera del Golfo. No se puede autorizar ni firmar."
        meta={<><Badge tone="blocked" icon="candado">Firma deshabilitada</Badge><span className="bp-caption">Incidencia INC-0031, hoy 13:58</span></>}
      />
      <PaymentSteps steps={PAYMENT_STEPS.map((label, i) => ({ label, state: i === 0 ? "done" : i === 1 ? "blocked" : "todo" }))} />

      <div className="bp-grid-2">
        <div className="bp-stack">
          <Panel title="Diferencia detectada en el destino" priority={1}>
            <AddressCompare state="blocked" registered={demo.registered} requested={demo.requested} />
          </Panel>
          <Panel title="Detalle de la solicitud" aside={<span className="bp-caption">{demo.id}</span>}>
            <KeyValueList items={[
              { label: "Importe", value: <Amount value={demo.amount} /> },
              { label: "Proveedor", value: demo.supplier },
              { label: "Solicitado por", value: "Luis Garza, compras" },
            ]} />
          </Panel>
          <Panel title="Motivo del bloqueo" aside={<Badge tone="blocked">2 de 3 fallaron</Badge>} flush>
            <VerificationList checks={checks} />
          </Panel>
        </div>
        <div className="bp-stack">
          <Panel title="Qué hacer ahora" priority={2}>
            <div className="bp-actions">
              {/* Muestra solo las acciones que el backend realmente soporte. */}
              <Alert tone="info" title="Confirma por el teléfono registrado">833 000 0000 (ficticio). No uses los datos del mensaje que pidió el cambio.</Alert>
              <Button variant="primary" icon="cerrar" block>Rechazar pago</Button>
              <Button variant="danger" icon="bandera" block>Marcar como intento de fraude</Button>
              <Tooltip block id="tip-aut" content="No disponible: el destino no coincide con el registrado.">
                <Button block icon="candado" disabled aria-describedby="tip-aut">Autorizar pago</Button>
              </Tooltip>
            </div>
          </Panel>
          <Panel title="Estado de seguridad">
            <TangemStatus connection="demo" signature="unavailable" />
          </Panel>
          <Panel title="Registro de la incidencia">
            <EventTimeline events={events} />
          </Panel>
        </div>
      </div>
    </AppShell>
  );
}
