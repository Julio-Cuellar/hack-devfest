import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import App from './App'
import './design/tokens.css'
import './design/components/boveda-ui.css'
import { SessionProvider } from './session'
import './styles.css'

const root = document.getElementById('root')

if (!root) {
  throw new Error('Falta el elemento raíz de la aplicación.')
}

createRoot(root).render(
  <StrictMode>
    <SessionProvider>
      <App />
    </SessionProvider>
  </StrictMode>,
)
