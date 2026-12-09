import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from 'react'
import { api } from './api/client'
import type { Role, SessionUser } from './types.provisional'

interface SessionValue {
  user: SessionUser | null
  loading: boolean
  login: (role: Role, code: string) => Promise<void>
  logout: () => Promise<void>
}

const SessionContext = createContext<SessionValue | null>(null)

export function SessionProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<SessionUser | null>(null)
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    let alive = true
    void api.getSession().then((u) => {
      if (alive) {
        setUser(u)
        setLoading(false)
      }
    })
    return () => {
      alive = false
    }
  }, [])

  const login = useCallback(async (role: Role, code: string) => {
    setUser(await api.login(role, code))
  }, [])

  const logout = useCallback(async () => {
    await api.logout()
    setUser(null)
  }, [])

  const value = useMemo(() => ({ user, loading, login, logout }), [user, loading, login, logout])
  return <SessionContext.Provider value={value}>{children}</SessionContext.Provider>
}

export function useSession(): SessionValue {
  const ctx = useContext(SessionContext)
  if (!ctx) throw new Error('useSession debe usarse dentro de SessionProvider.')
  return ctx
}
