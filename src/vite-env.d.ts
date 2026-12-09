/// <reference types="vite/client" />

interface ImportMetaEnv {
  /** `api` = datos del servidor; cualquier otro valor (o ausente) = demostración con mock. */
  readonly VITE_DATA_MODE?: string
}
