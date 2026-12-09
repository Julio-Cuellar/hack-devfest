import { useEffect, useState } from 'react'
import { Button } from './ui'

interface InstallPromptEvent extends Event {
  prompt: () => Promise<void>
  userChoice: Promise<{ outcome: 'accepted' | 'dismissed' }>
}

const isStandalone = () =>
  window.matchMedia('(display-mode: standalone)').matches || (navigator as Navigator & { standalone?: boolean }).standalone === true

// iPadOS se identifica como Mac con pantalla táctil.
const isIos = () => /iPhone|iPad|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1)

/** «Instalar» donde el navegador lo permite; instrucciones de pantalla de inicio donde hacen falta (Safari en iOS). */
export function InstallCard() {
  const [prompt, setPrompt] = useState<InstallPromptEvent | null>(null)
  const [installed, setInstalled] = useState(isStandalone)

  useEffect(() => {
    const onPrompt = (e: Event) => {
      e.preventDefault()
      setPrompt(e as InstallPromptEvent)
    }
    const onInstalled = () => {
      setInstalled(true)
      setPrompt(null)
    }
    window.addEventListener('beforeinstallprompt', onPrompt)
    window.addEventListener('appinstalled', onInstalled)
    return () => {
      window.removeEventListener('beforeinstallprompt', onPrompt)
      window.removeEventListener('appinstalled', onInstalled)
    }
  }, [])

  if (installed) return null

  if (prompt) {
    return (
      <Button
        variant="secondary"
        onClick={() => {
          void prompt.prompt().then(() => setPrompt(null))
        }}
      >
        Instalar
      </Button>
    )
  }

  if (isIos()) {
    return (
      <details className="install-help">
        <summary>Instalar en iPhone o iPad</summary>
        <ol>
          <li>
            En Safari, toca <strong>Compartir</strong> (el cuadrado con la flecha hacia arriba).
          </li>
          <li>
            Elige <strong>Añadir a pantalla de inicio</strong>.
          </li>
          <li>
            Toca <strong>Añadir</strong>. Se abrirá como app, sin barra del navegador.
          </li>
        </ol>
      </details>
    )
  }

  return null
}
