import { useEffect, useRef, useState, type FormEvent } from 'react'
import { api } from '../api/client'
import { Alert, Button, FieldError, Skeleton } from '../components/ui'
import { go, href } from '../router'
import { useSession } from '../session'
import { ApiError, type Supplier } from '../types.provisional'

export function NewOrderPage() {
  const { user } = useSession()
  const [suppliers, setSuppliers] = useState<Supplier[] | null>(null)
  const [supplierId, setSupplierId] = useState('')
  const [concept, setConcept] = useState('')
  const [amount, setAmount] = useState('')
  const [destination, setDestination] = useState('')
  const [fields, setFields] = useState<Record<string, string>>({})
  const [formError, setFormError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)
  const inFlight = useRef(false)

  useEffect(() => {
    void api
      .listSuppliers()
      .then((s) => {
        setSuppliers(s)
        if (s[0]) setSupplierId(s[0].id)
      })
      .catch(() => setFormError('No pudimos cargar el catálogo de proveedores.'))
  }, [])

  if (user && user.role !== 'accountant') {
    return (
      <>
        <h1 className="bp-h1" tabIndex={-1} data-main-heading>
          Nueva orden
        </h1>
        <Alert kind="info" title="Solo el contador captura órdenes">
          Tu rol puede consultar la bandeja de la empresa, rechazar y solicitar revisión.
        </Alert>
        <p>
          <a href={href.inbox}>Ir a la bandeja</a>
        </p>
      </>
    )
  }

  const supplier = suppliers?.find((s) => s.id === supplierId)

  const submit = async (ev: FormEvent) => {
    ev.preventDefault()
    if (inFlight.current) return
    inFlight.current = true
    setBusy(true)
    setFields({})
    setFormError(null)
    try {
      const order = await api.createOrder({ supplierId, concept, amount: amount.trim(), requestedDestination: destination.trim() })
      go(href.detail(order.id))
    } catch (e) {
      if (e instanceof ApiError && e.fields) {
        setFields(e.fields)
        document.getElementById('form-summary')?.focus()
      }
      setFormError(
        e instanceof ApiError ? e.message : 'No pudimos conectar con el servidor. Tus datos siguen aquí; inténtalo otra vez.',
      )
    } finally {
      inFlight.current = false
      setBusy(false)
    }
  }

  const errorKeys = Object.keys(fields)

  return (
    <>
      <p className="breadcrumb">
        <a href={href.inbox}>← Bandeja</a>
      </p>
      <h1 className="bp-h1" tabIndex={-1} data-main-heading>
        Nueva orden de pago
      </h1>
      <p className="lead">El servidor toma la red, el activo y el destino registrado del catálogo y compara el destino que captures.</p>

      {formError ? (
        <div id="form-summary" tabIndex={-1}>
          <Alert kind="error" title={formError} live>
            {errorKeys.length > 0 ? <p>Corrige los campos marcados y vuelve a enviar.</p> : null}
          </Alert>
        </div>
      ) : null}

      {!suppliers ? (
        <Skeleton lines={4} />
      ) : (
        <form onSubmit={(e) => void submit(e)} noValidate className="bp-panel form" style={{ padding: 20 }}>
          <div className={`bp-field${fields.supplierId ? ' bp-field--error' : ''}`}>
            <label className="bp-label" htmlFor="supplier">Proveedor</label>
            <select
              id="supplier"
              className="bp-select"
              value={supplierId}
              onChange={(e) => setSupplierId(e.target.value)}
              aria-invalid={fields.supplierId ? true : undefined}
              aria-describedby={fields.supplierId ? 'supplier-err' : 'supplier-help'}
            >
              {suppliers.map((s) => (
                <option key={s.id} value={s.id}>
                  {s.name}
                </option>
              ))}
            </select>
            <p id="supplier-help" className="bp-help">
              Red: {supplier?.network ?? '—'} · Activo: {supplier?.asset ?? '—'}
            </p>
            {fields.supplierId ? (
              <FieldError id="supplier-err">{fields.supplierId}</FieldError>
            ) : null}
          </div>

          <div className="bp-field">
            <label className="bp-label" htmlFor="concept">Concepto de la compra (opcional)</label>
            <input
              id="concept"
              name="concept"
              className="bp-input"
              type="text"
              autoComplete="off"
              maxLength={120}
              placeholder="Ej. Factura OR-2291 · perfil PTR 4×4…"
              value={concept}
              onChange={(e) => setConcept(e.target.value)}
            />
          </div>

          <div className={`bp-field${fields.amount ? ' bp-field--error' : ''}`}>
            <label className="bp-label" htmlFor="amount">Importe</label>
            <input
              id="amount"
              className="bp-input"
              type="text"
              inputMode="decimal"
              autoComplete="off"
              value={amount}
              onChange={(e) => setAmount(e.target.value)}
              aria-invalid={fields.amount ? true : undefined}
              aria-describedby={fields.amount ? 'amount-err' : 'amount-help'}
            />
            <p id="amount-help" className="bp-help">
              Número con punto decimal, por ejemplo 18450.00.
            </p>
            {fields.amount ? (
              <FieldError id="amount-err">{fields.amount}</FieldError>
            ) : null}
          </div>

          <div className={`bp-field${fields.requestedDestination ? ' bp-field--error' : ''}`}>
            <label className="bp-label" htmlFor="destination">Destino solicitado</label>
            <input
              id="destination"
              type="text"
              className="bp-input bp-input--mono"
              autoComplete="off"
              autoCapitalize="off"
              autoCorrect="off"
              spellCheck={false}
              value={destination}
              onChange={(e) => setDestination(e.target.value)}
              aria-invalid={fields.requestedDestination ? true : undefined}
              aria-describedby={fields.requestedDestination ? 'destination-err' : 'destination-help'}
            />
            <p id="destination-help" className="bp-help">
              Dirección de la wallet de pago. Se compara con la registrada del proveedor.
            </p>
            {fields.requestedDestination ? (
              <FieldError id="destination-err">{fields.requestedDestination}</FieldError>
            ) : null}
          </div>

          <div className="actions">
            <Button type="submit" busy={busy}>
              {busy ? 'Guardando orden' : 'Guardar orden'}
            </Button>
            <a className="bp-btn bp-btn--secondary" href={href.inbox}>
              Cancelar
            </a>
          </div>
        </form>
      )}
    </>
  )
}
