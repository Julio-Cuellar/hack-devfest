// Datos ficticios de ejemplo. Mismas dos órdenes que el recorrido de aceptación:
// mismo proveedor, importe, activo y red; solo cambia el destino solicitado.
// Fuente de los destinos: vector «Normal» de la sección Test Cases de ERC-55 (antes EIP-55, «Mixed-case checksum
// address encoding»): https://github.com/ethereum/ERCs/blob/master/ERCS/erc-55.md — dirección pública de prueba.
// El destino alterado de la orden A es ese mismo vector con un solo carácter distinto (no es un vector publicado).
import type { OrderDetail, SessionUser, Supplier } from '../types.provisional'

export const REGISTERED_DESTINATION = '0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAed'
// Igual que el registrado salvo el último carácter (d → 9).
export const ALTERED_DESTINATION = '0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAe9'

// Proveedor y concepto ficticios: el mismo en las órdenes A y B (mismo importe, activo y red).
export const SUPPLIER_NAME = 'Suministros Orión del Norte S.A. de C.V.'
export const CONCEPT = 'Factura OR-2291 · 40 tramos de perfil PTR 4×4'
export const AMOUNT = '18450.00'

export const COMPANY_NAME = 'Pyme Demo S.A.'
export const NETWORK_LABEL = 'Sepolia (red de prueba)'
export const ASSET_LABEL = 'USDC (prueba)'

export const DEMO_USERS: Record<'accountant' | 'owner', SessionUser> = {
  accountant: { id: 'u-contador', name: 'Carla Contadora', role: 'accountant', companyName: COMPANY_NAME },
  owner: { id: 'u-dueno', name: 'Diego Dueño', role: 'owner', companyName: COMPANY_NAME },
}

export const SUPPLIERS: Supplier[] = [
  { id: 's-orion', name: SUPPLIER_NAME, network: NETWORK_LABEL, asset: ASSET_LABEL },
]

// Fechas relativas a «ahora» para que el historial de ejemplo nunca quede en el futuro.
const base = Date.now() - 60 * 60_000
const at = (min: number) => new Date(base + min * 60_000).toISOString()

export function seedOrders(): OrderDetail[] {
  return [
    {
      id: 'o-orden-a',
      supplierName: SUPPLIER_NAME,
      concept: CONCEPT,
      amount: AMOUNT,
      asset: ASSET_LABEL,
      network: NETWORK_LABEL,
      status: 'blocked',
      createdAt: at(0),
      createdByName: DEMO_USERS.accountant.name,
      reviewSimulated: false,
      registeredDestination: REGISTERED_DESTINATION,
      requestedDestination: ALTERED_DESTINATION,
      reason:
        'El destino solicitado no coincide con el destino registrado del proveedor en el catálogo.',
      events: [
        {
          id: 'e-a1',
          type: 'created',
          reason: null,
          createdAt: at(0),
          actorName: DEMO_USERS.accountant.name,
          integrationReference: null,
          simulated: false,
        },
        {
          id: 'e-a2',
          type: 'blocked',
          reason:
            'El destino solicitado no coincide con el destino registrado del proveedor en el catálogo.',
          createdAt: at(0),
          actorName: null,
          integrationReference: null,
          simulated: false,
        },
      ],
    },
    {
      id: 'o-orden-b',
      supplierName: SUPPLIER_NAME,
      concept: CONCEPT,
      amount: AMOUNT,
      asset: ASSET_LABEL,
      network: NETWORK_LABEL,
      status: 'pending',
      createdAt: at(5),
      createdByName: DEMO_USERS.accountant.name,
      reviewSimulated: false,
      registeredDestination: REGISTERED_DESTINATION,
      requestedDestination: REGISTERED_DESTINATION,
      reason: null,
      events: [
        {
          id: 'e-b1',
          type: 'created',
          reason: null,
          createdAt: at(5),
          actorName: DEMO_USERS.accountant.name,
          integrationReference: null,
          simulated: false,
        },
      ],
    },
  ]
}
