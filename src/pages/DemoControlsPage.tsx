import { IS_MOCK, mockControl, resetDemo, type MockReviewOutcome } from '../api/client'
import { Alert } from '../components/ui'
import { href } from '../router'

const OUTCOMES: { value: MockReviewOutcome; label: string }[] = [
  { value: 'ok', label: 'Revisión solicitada (simulación)' },
  { value: 'off', label: 'Tangem pendiente de conexión' },
  { value: 'failed', label: 'Fallo confirmado' },
  { value: 'uncertain', label: 'Resultado incierto' },
  { value: 'simulated', label: 'Simulación etiquetada' },
]

// Controles internos de la demostración. No forman parte del flujo operativo: solo existen en modo demo
// y se llega desde el pie de página.
export function DemoControlsPage() {
  if (!IS_MOCK) {
    return (
      <>
        <h1 className="bp-h1" tabIndex={-1} data-main-heading>
          Controles de la demostración
        </h1>
        <Alert kind="info" title="No disponible con datos del servidor" />
      </>
    )
  }
  return (
    <>
      <h1 className="bp-h1" tabIndex={-1} data-main-heading>
        Controles de la demostración
      </h1>
      <p className="lead">
        Sin servidor ni Tangem conectados. Elige qué responde «Solicitar revisión» en la orden B. Las órdenes y su historial se guardan en este
        navegador.
      </p>
      <div className="bp-panel auth-form">
        <div className="bp-field">
          <label className="bp-label" htmlFor="mock-outcome">
            Resultado de «Solicitar revisión»
          </label>
          <select
            id="mock-outcome"
            name="mock-outcome"
            className="bp-select"
            defaultValue={mockControl.reviewOutcome}
            onChange={(e) => {
              mockControl.reviewOutcome = e.target.value as MockReviewOutcome
            }}
          >
            {OUTCOMES.map((o) => (
              <option key={o.value} value={o.value}>
                {o.label}
              </option>
            ))}
          </select>
        </div>
        <button
          type="button"
          className="bp-btn bp-btn--secondary"
          onClick={() => {
            resetDemo()
            window.location.hash = href.inbox
            window.location.reload()
          }}
        >
          Reiniciar la demostración
        </button>
      </div>
      <p>
        <a href={href.inbox}>← Volver a la bandeja</a>
      </p>
    </>
  )
}
