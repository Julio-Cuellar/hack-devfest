import { useEffect, type ReactNode } from 'react'
import { IS_MOCK, mockControl, type MockReviewOutcome } from './api/client'
import { DemoBanner } from './design/components/Basics'
import logoUrl from './design/assets/logos/logo-horizontal.svg'
import { Alert, Button } from './components/ui'
import { InboxPage } from './pages/InboxPage'
import { LandingPage } from './pages/LandingPage'
import { LoginPage } from './pages/LoginPage'
import { NewOrderPage } from './pages/NewOrderPage'
import { OrderDetailPage } from './pages/OrderDetailPage'
import { go, href, useRoute, type Route } from './router'
import { useSession } from './session'

const OUTCOMES: { value: MockReviewOutcome; label: string }[] = [
  { value: 'off', label: 'Tangem pendiente de conexión' },
  { value: 'ok', label: 'Revisión solicitada (simulación)' },
  { value: 'failed', label: 'Fallo confirmado' },
  { value: 'uncertain', label: 'Resultado incierto' },
  { value: 'simulated', label: 'Simulación etiquetada' },
]

// Controles solo del mock, al final de la pantalla para no desplazar el contenido en móvil.
function MockPanel() {
  return (
    <details className="mock-panel">
      <summary>Controles de ejemplo (solo mock)</summary>
      <p className="hint">Sin servidor ni Tangem conectados. Los datos se pierden al recargar.</p>
      <div className="bp-field">
        <label className="bp-label" htmlFor="mock-outcome">
          Resultado de «Solicitar revisión»
        </label>
        <select
          id="mock-outcome"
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
    </details>
  )
}

function Page({ route }: { route: Route }): ReactNode {
  switch (route.name) {
    case 'landing':
      return <LandingPage />
    case 'login':
      return <LoginPage />
    case 'inbox':
      return <InboxPage />
    case 'new':
      return <NewOrderPage />
    case 'detail':
      return <OrderDetailPage key={route.id} id={route.id} />
    default:
      return (
        <>
          <h1 className="bp-h1" tabIndex={-1} data-main-heading>
            Página no encontrada
          </h1>
          <p>
            <a href={href.landing}>Volver al inicio</a>
          </p>
        </>
      )
  }
}

export default function App() {
  const route = useRoute()
  const { user, loading, logout } = useSession()
  const isApp = route.name === 'inbox' || route.name === 'new' || route.name === 'detail'

  // Cada cambio de pantalla lleva el foco al título (teclado y lector de pantalla).
  useEffect(() => {
    document.querySelector<HTMLElement>('[data-main-heading]')?.focus({ preventScroll: true })
    window.scrollTo({ top: 0 })
  }, [route])

  // Pantallas internas requieren sesión; el servidor real la exige también.
  useEffect(() => {
    if (!loading && isApp && !user) go(href.login)
  }, [loading, isApp, user])

  return (
    <div className="bp-root">
      <a
        className="bp-skip"
        href="#contenido"
        onClick={(e) => {
          e.preventDefault()
          document.querySelector<HTMLElement>('[data-main-heading]')?.focus()
        }}
      >
        Saltar al contenido
      </a>
      <DemoBanner>Datos ficticios de demostración</DemoBanner>
      <header className="topbar">
        <div className="topbar-inner">
          <a className="brand" href={href.landing}>
            <img src={logoUrl} alt="Bóveda PyME" width={146} height={28} />
          </a>
          <nav aria-label="Principal" className="nav">
            {user ? (
              <>
                <a href={href.inbox}>Bandeja</a>
                {user.role === 'accountant' ? <a href={href.new}>Nueva orden</a> : null}
                <span className="who">
                  {user.name} · {user.role === 'owner' ? 'Dueño' : 'Contador'}
                </span>
                <Button variant="secondary" onClick={() => void logout().then(() => go(href.landing))}>
                  Salir
                </Button>
              </>
            ) : (
              <a href={href.login}>Entrar a la demo</a>
            )}
          </nav>
        </div>
      </header>
      <main id="contenido" className="page">
        <div className="page-stack">
          {isApp && loading ? <Alert kind="info" title="Cargando sesión…" /> : <Page route={route} />}
          {IS_MOCK && isApp ? <MockPanel /> : null}
        </div>
      </main>
      <footer className="footer">Bóveda PyME · demo con datos y fondos de prueba · la revisión se detiene antes de firmar</footer>
    </div>
  )
}
