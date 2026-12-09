import { useEffect, type ReactNode } from 'react'
import { FICTITIOUS_DATA, IS_MOCK } from './api/client'
import { DemoBanner } from './design/components/Basics'
import logoUrl from './design/assets/logos/logo-horizontal.svg'
import { Alert, Button } from './components/ui'
import { DemoControlsPage } from './pages/DemoControlsPage'
import { InboxPage } from './pages/InboxPage'
import { LandingPage } from './pages/LandingPage'
import { LoginPage, ServiceDown } from './pages/LoginPage'
import { NewOrderPage } from './pages/NewOrderPage'
import { OrderDetailPage } from './pages/OrderDetailPage'
import { go, href, useRoute, type Route } from './router'
import { useSession } from './session'

function Page({ route }: { route: Route }): ReactNode {
  switch (route.name) {
    case 'landing':
      return <LandingPage />
    case 'login':
      return <LoginPage />
    case 'demo':
      return <DemoControlsPage />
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
  const { user, loading, logout, service, recheck } = useSession()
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
      {IS_MOCK || FICTITIOUS_DATA ? <DemoBanner>Datos ficticios · la revisión de Tangem es simulada</DemoBanner> : null}
      <header className="topbar">
        <div className="topbar-inner">
          <a className="brand" href={href.landing}>
            <img src={logoUrl} alt="Bóveda PyME" width={146} height={28} />
          </a>
          <nav aria-label="Principal" className="nav">
            {user ? (
              <>
                <span className="nav-links">
                  <a href={href.inbox}>Bandeja</a>
                  {user.role === 'accountant' ? <a href={href.new}>Nueva orden</a> : null}
                  <span className="who">
                    {user.name} · {user.role === 'owner' ? 'Dueño' : 'Contador'}
                  </span>
                </span>
                <Button variant="secondary" className="nav-exit" onClick={() => void logout().then(() => go(href.landing))}>
                  Salir
                </Button>
              </>
            ) : route.name === 'login' ? null : (
              <a href={href.login} className={route.name === 'landing' ? 'nav-entry nav-entry--dup' : 'nav-entry'}>
                Entrar
              </a>
            )}
          </nav>
        </div>
      </header>
      <main id="contenido" className={route.name === 'landing' ? 'page page--landing' : 'page'}>
        <div className="page-stack">
          {isApp && loading ? (
            <Alert kind="info" title="Cargando sesión…" />
          ) : isApp && service === 'down' ? (
            <ServiceDown onRetry={recheck} />
          ) : (
            <Page route={route} />
          )}
        </div>
      </main>
      <footer className="footer">
        <span>
          {IS_MOCK
            ? 'Bóveda PyME · demostración con datos y fondos de prueba · la revisión se detiene antes de firmar'
            : 'Bóveda PyME · la revisión se detiene antes de firmar'}
        </span>
        {IS_MOCK ? <a href={href.demo}>Controles de la demostración</a> : null}
      </footer>
    </div>
  )
}
