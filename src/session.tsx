import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from 'react'
import { IS_MOCK, api, probeService } from './api/client'
import type { Role, SessionUser } from './types.provisional'

interface SessionValue {
  user: SessionUser | null
  loading: boolean
  /** 'down' solo en modo `api` cuando el servidor no responde. */
  service: 'up' | 'down'
  recheck: () => void
  login: (role: Role, code: string) => Promise<void>
  logout: () => Promise<void>
}

const SessionContext = createContext<SessionValue | null>(null)

export function SessionProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<SessionUser | null>(null)
  const [loading, setLoading] = useState(true)
  const [service, setService] = useState<'up' | 'down'>('up')
  const [tick, setTick] = useState(0)
  const recheck = useCallback(() => {
    setLoading(true)
    setTick((n) => n + 1)
  }, [])

  useEffect(() => {
    let alive = true
    void (async () => {
      const state = IS_MOCK ? 'up' : await probeService()
      const u = state === 'up' ? await api.getSession() : null
      if (alive) {
        setService(state)
        setUser(u)
        setLoading(false)
      }
    })()
    return () => {
      alive = false
    }
  }, [tick])

  const login = useCallback(async (role: Role, code: string) => {
    setUser(await api.login(role, code))
  }, [])

  const logout = useCallback(async () => {
    await api.logout()
    setUser(null)
  }, [])

  const value = useMemo(() => ({ user, loading, service, recheck, login, logout }), [user, loading, service, recheck, login, logout])
  return <SessionContext.Provider value={value}>{children}</SessionContext.Provider>
}

export function useSession(): SessionValue {
  const ctx = useContext(SessionContext)
  if (!ctx) throw new Error('useSession debe usarse dentro de SessionProvider.')
  return ctx
}
