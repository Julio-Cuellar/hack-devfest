// Router mínimo por hash (#/ruta): sin dependencias y sin configurar el servidor.
import { useEffect, useState } from 'react'

export type Route =
  | { name: 'landing' }
  | { name: 'login' }
  | { name: 'inbox' }
  | { name: 'new' }
  | { name: 'demo' }
  | { name: 'detail'; id: string }
  | { name: 'notfound' }

export function parseRoute(hash: string): Route {
  const path = hash.replace(/^#/, '') || '/'
  if (path === '/') return { name: 'landing' }
  if (path === '/entrar') return { name: 'login' }
  if (path === '/demo') return { name: 'demo' }
  if (path === '/app') return { name: 'inbox' }
  if (path === '/app/nueva') return { name: 'new' }
  const m = /^\/app\/ordenes\/([\w-]+)$/.exec(path)
  if (m?.[1]) return { name: 'detail', id: m[1] }
  return { name: 'notfound' }
}

export function useRoute(): Route {
  const [route, setRoute] = useState<Route>(() => parseRoute(window.location.hash))
  useEffect(() => {
    const onChange = () => setRoute(parseRoute(window.location.hash))
    window.addEventListener('hashchange', onChange)
    return () => window.removeEventListener('hashchange', onChange)
  }, [])
  return route
}

export const href = {
  landing: '#/',
  login: '#/entrar',
  inbox: '#/app',
  demo: '#/demo',
  new: '#/app/nueva',
  detail: (id: string) => `#/app/ordenes/${id}`,
}

export function go(to: string): void {
  window.location.hash = to
}
