import { useEffect, useId, useRef, useState, type ElementType, type InputHTMLAttributes, type ReactNode } from "react";
import { Icon, type IconName } from "./Icon";
import { DemoBanner } from "./Basics";

/* ==========================================================================
   AppShell: sidebar + topbar + navegación móvil.
   No depende de ningún router. Pasa tu componente de enlace en `linkAs`
   (p. ej. Link de react-router) o deja <a> por defecto.
   ========================================================================== */
export interface NavItem {
  label: string;
  href: string;
  icon: IconName;
  /** Contador rojo (p. ej. pagos bloqueados). */
  count?: number;
  countLabel?: string;
  /** Mostrar en la barra inferior móvil (máx. 4). */
  mobile?: boolean;
}

export interface AppShellProps {
  logoSrc: string;
  nav: NavItem[];
  settingsNav?: NavItem[];
  currentHref: string;
  /** Título o migas de pan en la barra superior. */
  title: ReactNode;
  user?: { name: string; role?: string; initials: string };
  company?: string;
  /** Contenido al pie del sidebar, p. ej. <TangemStatus compact />. */
  sidebarFooter?: ReactNode;
  /** Muestra la banda de datos ficticios. Activar en la demo. */
  demo?: boolean;
  linkAs?: ElementType;
  children: ReactNode;
}

export function AppShell({ logoSrc, nav, settingsNav = [], currentHref, title, user, company, sidebarFooter, demo, linkAs: L = "a", children }: AppShellProps) {
  const [open, setOpen] = useState(false);
  const linkProps = (href: string) => (L === "a" ? { href } : { to: href });
  const item = (n: NavItem) => (
    <li key={n.href}>
      <L {...linkProps(n.href)} aria-current={n.href === currentHref ? "page" : undefined} onClick={() => setOpen(false)}>
        <Icon name={n.icon} />
        {n.label}
        {!!n.count && <span className="bp-nav__count" aria-label={n.countLabel ?? `${n.count} pendientes`}>{n.count}</span>}
      </L>
    </li>
  );

  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => e.key === "Escape" && setOpen(false);
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [open]);

  const mobileItems = nav.filter((n) => n.mobile).slice(0, 4);

  return (
    <div className="bp-root">
      <a className="bp-skip" href="#bp-contenido">Saltar al contenido</a>
      <div className="bp-shell">
        <aside className="bp-sidebar" aria-label="Navegación principal" data-open={open} id="bp-sidebar">
          <div className="bp-sidebar__brand"><img src={logoSrc} alt="Bóveda PyME" /></div>
          <nav>
            <ul className="bp-nav">{nav.map(item)}</ul>
            {settingsNav.length > 0 && (
              <>
                <p className="bp-nav__group">Configuración</p>
                <ul className="bp-nav">{settingsNav.map(item)}</ul>
              </>
            )}
          </nav>
          {sidebarFooter && <div className="bp-sidebar__foot">{sidebarFooter}</div>}
        </aside>

        <div className="bp-main">
          {demo && <DemoBanner />}
          <header className="bp-topbar">
            <button type="button" className="bp-btn bp-btn--ghost bp-btn--sm bp-menu-btn" aria-label="Abrir menú" aria-expanded={open} aria-controls="bp-sidebar" onClick={() => setOpen((v) => !v)}>
              <Icon name={open ? "cerrar" : "menu"} />
            </button>
            {typeof title === "string" ? <h1 className="bp-topbar__title">{title}</h1> : title}
            <div className="bp-topbar__spacer" />
            {company && <span className="bp-topbar__hide-sm bp-caption">{company}</span>}
            {user && (
              <div className="bp-user">
                <span className="bp-avatar" aria-hidden="true">{user.initials}</span>
                <span className="bp-topbar__hide-sm">{user.name}{user.role ? `, ${user.role}` : ""}</span>
              </div>
            )}
          </header>
          <main id="bp-contenido" className="bp-content">{children}</main>
        </div>
      </div>

      {mobileItems.length > 0 && (
        <nav className="bp-tabbar" aria-label="Navegación móvil">
          {mobileItems.map((n) => (
            <L key={n.href} {...linkProps(n.href)} aria-current={n.href === currentHref ? "page" : undefined}>
              <Icon name={n.icon} size={22} />
              {!!n.count && <span className="bp-tabbar__badge" aria-hidden="true">{n.count}</span>}
              {n.label}
            </L>
          ))}
        </nav>
      )}
    </div>
  );
}

/** Migas de pan para la topbar: <Breadcrumbs items={[{label:"Pagos", href:"/pagos"}]} current="PAG-0142" /> */
export function Breadcrumbs({ items, current, linkAs: L = "a" }: { items: Array<{ label: string; href: string }>; current: string; linkAs?: ElementType }) {
  return (
    <nav className="bp-topbar__crumbs" aria-label="Ruta">
      {items.map((i) => (
        <span key={i.href} style={{ display: "contents" }}>
          <L {...(L === "a" ? { href: i.href } : { to: i.href })}>{i.label}</L>
          <span aria-hidden="true">/</span>
        </span>
      ))}
      <h1 className="bp-topbar__title" aria-current="page">{current}</h1>
    </nav>
  );
}

/* ==========================================================================
   Modal: usa <dialog> nativo (foco atrapado y Esc sin dependencias).
   ========================================================================== */
export interface ModalProps {
  open: boolean;
  onClose: () => void;
  title: string;
  children: ReactNode;
  /** Botones del pie. Pon primero la acción secundaria. */
  footer: ReactNode;
}
export function Modal({ open, onClose, title, children, footer }: ModalProps) {
  const ref = useRef<HTMLDialogElement>(null);
  const tid = useId();
  useEffect(() => {
    const d = ref.current;
    if (!d) return;
    if (open && !d.open) d.showModal();
    if (!open && d.open) d.close();
  }, [open]);
  return (
    <dialog ref={ref} className="bp-modal bp-root" aria-labelledby={tid} onClose={onClose} onCancel={onClose} style={{ padding: 0, border: 0 }}>
      <div className="bp-modal__head"><h2 className="bp-h2" id={tid}>{title}</h2></div>
      <div className="bp-modal__body">{children}</div>
      <div className="bp-modal__foot">{footer}</div>
    </dialog>
  );
}

/* ==========================================================================
   TextField con etiqueta, ayuda y error accesibles.
   ========================================================================== */
export interface TextFieldProps extends InputHTMLAttributes<HTMLInputElement> {
  label: string;
  help?: string;
  error?: string;
  /** Fuente monoespaciada para CLABE o direcciones. */
  mono?: boolean;
}
export function TextField({ label, help, error, mono, id, className, ...rest }: TextFieldProps) {
  const auto = useId();
  const fid = id ?? auto;
  const helpId = help ? `${fid}-help` : undefined;
  const errId = error ? `${fid}-err` : undefined;
  return (
    <div className={`bp-field${error ? " bp-field--error" : ""}`}>
      <label className="bp-label" htmlFor={fid}>{label}</label>
      <input
        id={fid}
        className={`bp-input${mono ? " bp-input--mono" : ""}${className ? ` ${className}` : ""}`}
        aria-invalid={error ? true : undefined}
        aria-describedby={[errId, helpId].filter(Boolean).join(" ") || undefined}
        {...rest}
      />
      {error && <span className="bp-field__error" id={errId}><Icon name="alertas" size={14} />{error}</span>}
      {help && <span className="bp-help" id={helpId}>{help}</span>}
    </div>
  );
}
