import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

// Rutas relativas: la app funciona en la raíz de un dominio o en una subruta (router por hash).
export default defineConfig({
  base: './',
  plugins: [react()],
})
