import { useRef, useState, type FormEvent } from 'react'
import { IS_MOCK, MOCK_ACCESS_CODE } from '../api/client'
import { Alert, Button, DemoChip } from '../components/ui'
import { go, href } from '../router'
import { useSession } from '../session'
import { ApiError, type Role } from '../types.provisional'

export function LoginPage() {
  const { login } = useSession()
  const [role, setRole] = useState<Role>('accountant')
  const [code, setCode] = useState('')
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)
  const inFlight = useRef(false)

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
      setError(e instanceof ApiError ? e.message : 'No pudimos conectar con el servidor. Inténtalo otra vez.')
    } finally {
      inFlight.current = false
      setBusy(false)
    }
  }

  return (
    <>
      <h1 className="bp-h1" tabIndex={-1} data-main-heading>
        Entrar a la demo
      </h1>
      <p className="lead">
        Elige el rol con el que probar el recorrido. El servidor valida el código de acceso; elegir un rol aquí no da permisos por sí solo.
      </p>

      {error ? (
        <Alert kind="error" title={error} live />
      ) : null}

      <form onSubmit={(e) => void submit(e)} noValidate className="bp-panel form" style={{ padding: 20 }}>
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

        <div className="bp-field">
          <label className="bp-label" htmlFor="code">Código de acceso</label>
          <input
            id="code"
            className="bp-input"
            type="password"
            autoComplete="off"
            value={code}
            onChange={(e) => setCode(e.target.value)}
            aria-invalid={error ? true : undefined}
          />
          {IS_MOCK ? (
            <p className="bp-help">
              Modo de ejemplo: el código es <code>{MOCK_ACCESS_CODE}</code>. Con el servidor real, cada rol tendrá su propio código.
            </p>
          ) : null}
        </div>

        <Button type="submit" busy={busy}>
          {busy ? 'Entrando' : 'Entrar'}
        </Button>
      </form>
    </>
  )
}
