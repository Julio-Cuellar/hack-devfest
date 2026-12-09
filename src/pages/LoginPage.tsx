import { useEffect, useRef, useState, type FormEvent } from 'react'
import { IS_MOCK, MOCK_ACCESS_CODE } from '../api/client'
import { Alert, Button, DemoChip, FieldError } from '../components/ui'
import { go, href } from '../router'
import { useSession } from '../session'
import { ApiError, type Role } from '../types.provisional'

export function LoginPage() {
  const { login, service, recheck } = useSession()
  const [role, setRole] = useState<Role>('accountant')
  const [code, setCode] = useState('')
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)
  const inFlight = useRef(false)
  const codeRef = useRef<HTMLInputElement>(null)
  const failed = useRef(false)

  // Tras un fallo, el foco vuelve al campo con el error (no se pierde en <body> ni salta al título).
  useEffect(() => {
    if (error && failed.current) {
      failed.current = false
      codeRef.current?.focus()
    }
  }, [error])

  const submit = async (ev: FormEvent) => {
    ev.preventDefault()
    if (inFlight.current) return
    inFlight.current = true
    setBusy(true)
    setError(null)
    try {
      await login(role, code)
      go(href.inbox)
    } catch (e) {
      failed.current = true
      setError(e instanceof ApiError ? e.message : 'No pudimos conectar con el servidor. Revisa tu conexión e inténtalo otra vez.')
    } finally {
      inFlight.current = false
      setBusy(false)
    }
  }

  if (service === 'down') return <ServiceDown onRetry={recheck} />

  return (
    <div className="auth">
      <h1 className="bp-h1" tabIndex={-1} data-main-heading>
        Abrir Bóveda
      </h1>
      <p className="lead">
        {IS_MOCK
          ? 'Demostración con datos ficticios. Elige el rol con el que recorrer el flujo.'
          : 'Escribe tu código de acceso. El servidor define tu identidad y tus permisos.'}
      </p>

      <form onSubmit={(e) => void submit(e)} noValidate className="bp-panel auth-form">
        {IS_MOCK ? (
          <fieldset>
            <legend>
              Rol <DemoChip />
            </legend>
            <div className="radio">
              <input id="role-acc" type="radio" name="role" checked={role === 'accountant'} onChange={() => setRole('accountant')} />
              <label htmlFor="role-acc">
                <strong>Contador</strong>
                <span className="hint">Captura órdenes y consulta las suyas.</span>
              </label>
            </div>
            <div className="radio">
              <input id="role-own" type="radio" name="role" checked={role === 'owner'} onChange={() => setRole('owner')} />
              <label htmlFor="role-own">
                <strong>Dueño</strong>
                <span className="hint">Ve la bandeja de la empresa, rechaza y solicita revisión.</span>
              </label>
            </div>
          </fieldset>
        ) : null}

        <div className={`bp-field${error ? ' bp-field--error' : ''}`}>
          <label className="bp-label" htmlFor="code">
            Código de acceso
          </label>
          <input
            ref={codeRef}
            id="code"
            name="code"
            className="bp-input"
            type="password"
            autoComplete="off"
            spellCheck={false}
            autoCapitalize="none"
            value={code}
            onChange={(e) => setCode(e.target.value)}
            aria-invalid={error ? true : undefined}
            aria-describedby={error ? 'code-help code-err' : 'code-help'}
          />
          <p id="code-help" className="bp-help">
            {IS_MOCK ? (
              <>
                Modo de demostración: el código es <code>{MOCK_ACCESS_CODE}</code>.
              </>
            ) : (
              'El servidor valida el código y asigna tu rol.'
            )}
          </p>
          {error ? <FieldError id="code-err">{error}</FieldError> : null}
        </div>

        <Button type="submit" busy={busy} block>
          {busy ? 'Entrando…' : 'Entrar'}
        </Button>
      </form>
    </div>
  )
}

export function ServiceDown({ onRetry }: { onRetry: () => void }) {
  return (
    <div className="auth">
      <h1 className="bp-h1" tabIndex={-1} data-main-heading>
        Servicio no disponible
      </h1>
      <Alert kind="error" title="No pudimos comunicarnos con el servidor de Bóveda" live>
        Tus órdenes no se modificaron. Intenta de nuevo en unos minutos; si sigue igual, avisa al equipo técnico.
      </Alert>
      <div className="actions">
        <Button onClick={onRetry}>Reintentar</Button>
      </div>
    </div>
  )
}
