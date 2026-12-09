import type { SVGProps, ReactElement } from "react";

/* Íconos originales de Bóveda PyME (rejilla 24px, trazo 1.75). Sin dependencias externas. */
const paths = {
  resumen: <><rect x="4" y="4" width="7" height="7" rx="1.5" /><rect x="13" y="4" width="7" height="4" rx="1.5" /><rect x="13" y="10" width="7" height="10" rx="1.5" /><rect x="4" y="13" width="7" height="7" rx="1.5" /></>,
  pagos: <><rect x="3" y="6" width="18" height="12" rx="2" /><path d="M3 10h18M7 14.5h4" /></>,
  proveedores: <><path d="M4 20V7.5L12 4l8 3.5V20M3 20h18M9.5 20v-4.5h5V20M8 10h2M14 10h2" /></>,
  alertas: <><path d="M12 4.5 20.5 19h-17L12 4.5ZM12 10v4M12 16.6v.1" /></>,
  auditoria: <><path d="M5 6h10M5 10.5h8M5 15h4" /><circle cx="17" cy="16" r="4" /><path d="M17 14.2V16l1.3 1" /></>,
  tangem: <><rect x="3" y="6" width="18" height="12" rx="2" /><rect x="6" y="9.5" width="4.5" height="4" rx="1" /></>,
  ajustes: <><path d="M4 7h9M17 7h3M4 17h3M11 17h9" /><circle cx="15" cy="7" r="2" /><circle cx="9" cy="17" r="2" /></>,
  check: <><path d="M5 12.5 10 17.5 19 7" /></>,
  validado: <><circle cx="12" cy="12" r="9" /><path d="M8.2 12.3l2.6 2.6 5-5.2" /></>,
  bloqueado: <><circle cx="12" cy="12" r="9" /><path d="M5.7 5.7l12.6 12.6" /></>,
  candado: <><rect x="5" y="11" width="14" height="9" rx="2" /><path d="M8 11V8a4 4 0 0 1 8 0v3M12 14.5v2" /></>,
  info: <><circle cx="12" cy="12" r="9" /><path d="M12 11v5M12 8v.1" /></>,
  pendiente: <><circle cx="12" cy="12" r="9" /><path d="M12 7.5V12l3 2" /></>,
  buscar: <><circle cx="11" cy="11" r="6.5" /><path d="M20 20l-4.4-4.4" /></>,
  menu: <><path d="M4 7h16M4 12h16M4 17h16" /></>,
  cerrar: <><path d="M6 6l12 12M18 6 6 18" /></>,
  copiar: <><rect x="9" y="9" width="11" height="11" rx="2" /><path d="M5 15V6a1 1 0 0 1 1-1h9" /></>,
  chevron: <><path d="M9.5 6l6 6-6 6" /></>,
  usuario: <><circle cx="12" cy="8" r="4" /><path d="M4.5 20c1.4-3.3 4.3-5 7.5-5s6.1 1.7 7.5 5" /></>,
  comparar: <><path d="M8 4 4 8l4 4M4 8h12M16 12l4 4-4 4M20 16H8" /></>,
  salir: <><path d="M14 4h5v16h-5M10 8l-4 4 4 4M6 12h10" /></>,
  telefono: <><path d="M6.5 4h3l1.5 4-2 1.2a10 10 0 0 0 5.8 5.8L16 13l4 1.5v3A2.5 2.5 0 0 1 17.5 20 14 14 0 0 1 4 6.5 2.5 2.5 0 0 1 6.5 4Z" /></>,
  bandera: <><path d="M5 21V4M5 4h11l-2 4 2 4H5" /></>,
  boveda: <><rect x="3.5" y="3.5" width="17" height="17" rx="3.5" /><circle cx="12" cy="12" r="4.5" /><path d="M16.5 12h2" /></>,
} satisfies Record<string, ReactElement>;

export type IconName = keyof typeof paths;

export interface IconProps extends Omit<SVGProps<SVGSVGElement>, "name"> {
  name: IconName;
  /** Tamaño en px. Por defecto 20. */
  size?: number;
  /** Texto para lectores de pantalla. Si se omite, el ícono es decorativo. */
  label?: string;
}

export function Icon({ name, size = 20, label, ...rest }: IconProps) {
  return (
    <svg
      viewBox="0 0 24 24"
      width={size}
      height={size}
      fill="none"
      stroke="currentColor"
      strokeWidth={1.75}
      strokeLinecap="round"
      strokeLinejoin="round"
      role={label ? "img" : undefined}
      aria-label={label}
      aria-hidden={label ? undefined : true}
      focusable="false"
      {...rest}
    >
      {paths[name]}
    </svg>
  );
}
