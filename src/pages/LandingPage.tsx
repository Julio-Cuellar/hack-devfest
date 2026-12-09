import { IS_MOCK, ALTERED_DESTINATION, REGISTERED_DESTINATION } from '../api/client'
import { InstallCard } from '../components/InstallCard'
import { Badge, Panel } from '../design/components/Basics'
import { AddressCompare, countDifferences } from '../design/components/Payment'
import { href } from '../router'

export function LandingPage() {
  const diffs = countDifferences(REGISTERED_DESTINATION, ALTERED_DESTINATION)
  // Posición (sobre los 40 caracteres tras «0x») del primer carácter alterado, para decirlo también con texto.
  const reg = REGISTERED_DESTINATION.slice(2)
  const req = ALTERED_DESTINATION.slice(2)
  const at = [...reg].findIndex((c, i) => c.toLowerCase() !== (req[i] ?? '').toLowerCase())
  return (
    <>
      <div className="hero-band">
      <section className="hero">
        <div className="hero__copy">
          <p className="eyebrow">Bóveda PyME</p>
          <h1 tabIndex={-1} data-main-heading>
            Verifica el destino antes de pagar
          </h1>
          <p className="lead">
            Bóveda compara el destino de cada orden con el registrado del proveedor y bloquea la que no coincide.
          </p>
          <div className="actions">
            <a className="bp-btn bp-btn--primary bp-btn--lg" href={href.login}>
              Abrir Bóveda
            </a>
            <InstallCard />
          </div>
        </div>

        <Panel
          title="Así se ve una orden bloqueada"
          aside={
            <span className="compare-aside">
              <Badge tone="neutral">Ejemplo</Badge>
              <Badge tone="blocked">
                {diffs} {diffs === 1 ? 'diferencia' : 'diferencias'}
              </Badge>
            </span>
          }
        >
          <AddressCompare registered={REGISTERED_DESTINATION} requested={ALTERED_DESTINATION} state="blocked" stacked />
          {at >= 0 ? (
            <p className="diff-note">
              Carácter alterado: posición {at + 1} de {reg.length}. Registrado <code>{reg[at]}</code>, solicitado <code>{req[at]}</code>.
            </p>
          ) : null}
          <p className="hint">Ejemplo con direcciones ficticias{IS_MOCK ? ' de la demostración' : ''}. No se mueve dinero.</p>
        </Panel>
      </section>
      </div>

      <section className="rule landing-rule" aria-label="Cómo funciona">
        <div>
          <h2 className="bp-h2">El problema</h2>
          <p>Un solo carácter distinto en una dirección de pago casi no se nota, y el dinero enviado no se recupera.</p>
        </div>
        <div>
          <h2 className="bp-h2">La regla</h2>
          <ol className="steps">
            <li>El servidor toma el destino registrado del catálogo, no el formulario.</li>
            <li>Si difiere, bloquea la orden y guarda el motivo.</li>
            <li>Si coincide, solo el dueño solicita la revisión en Tangem.</li>
          </ol>
        </div>
      </section>
    </>
  )
}
