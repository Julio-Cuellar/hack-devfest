import { Panel } from '../design/components/Basics'
import { href } from '../router'

export function LandingPage() {
  return (
    <>
      <section className="hero">
        <p className="eyebrow">Bóveda PyME</p>
        <h1 tabIndex={-1} data-main-heading>
          Que un pago nunca llegue a una cuenta distinta de la registrada
        </h1>
        <p className="lead">
          El contador captura la orden de pago. El dueño ve, lado a lado, el destino solicitado y el registrado del proveedor.
          Si no coinciden, el servidor bloquea la orden y guarda el motivo.
        </p>
        <a className="bp-btn bp-btn--primary bp-btn--lg" href={href.login}>
          Abrir demo
        </a>
      </section>

      <Panel title="El problema">
        <p style={{ margin: 0 }}>
          Una dirección de pago alterada por un solo carácter es difícil de notar y el dinero enviado no se recupera.
          Las PyMEs suelen validar a ojo.
        </p>
      </Panel>

      <Panel title="La regla">
        <ol className="steps">
          <li>
            <strong>El catálogo manda.</strong> El destino registrado del proveedor lo toma el servidor, no el formulario.
          </li>
          <li>
            <strong>Si difiere, se bloquea.</strong> La orden queda bloqueada, con el motivo y el historial, y nunca llega a Tangem.
          </li>
          <li>
            <strong>Si coincide, el dueño decide.</strong> Solo el dueño puede solicitar la revisión en Tangem. La demo se detiene antes de firmar o enviar fondos.
          </li>
        </ol>
      </Panel>

      <p className="hint">Demo con proveedor, direcciones y fondos de prueba. No se mueve dinero real.</p>
    </>
  )
}
