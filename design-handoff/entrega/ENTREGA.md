# Bóveda PyME: paquete de entrega

Borrador del 9 de diciembre de 2026, 15:00. Todo lo marcado **[CONFIRMAR]** depende del repo final o de la mesa.

Horario de trabajo, según la agenda publicada en Luma: code-freeze y subida a Kaggle de **16:30 a 17:00**. La página no incluye el enlace de Kaggle ni el formato de entrega.

## 1. Preguntas para la mesa (antes de las 15:30)

1. ¿Enlace exacto de la competencia o del writeup en Kaggle?
2. ¿Campos obligatorios? ¿Piden video, enlace a repo o enlace a demo?
3. ¿Aceptan un repo privado con acceso para jueces, o debe ser público?
4. Tangem: ¿la integración real es obligatoria o aceptan una demo simulada etiquetada?
5. ¿Qué evidencia aceptan del uso de Devin (enlace a sesión, PR revisado, captura)?
6. ¿Hubo ampliación del code-freeze de las 16:30?

## 2. Texto para Kaggle

**Título:** Bóveda PyME

**Subtítulo** (máx. ~80 caracteres): Verifica el destino de cada pago antes de que salga.

**Portada:** `kaggle-portada-1120x560.png` (proporción 2:1).

**Descripción:**

> Las PyMEs pierden dinero cuando alguien se hace pasar por un proveedor y pide pagar a una cuenta nueva. La dirección falsa suele empezar y terminar igual que la real, así que pasa una revisión rápida.
>
> Bóveda PyME compara cada solicitud de pago con el destino verificado del proveedor. Si un solo carácter difiere, el pago se bloquea, se registra una incidencia y la autorización queda deshabilitada. Si coincide, el pago queda validado, pero no se ejecuta: falta que una persona lo autorice y lo firme con su tarjeta Tangem.
>
> **Demostración**
> - Orden A, pago sospechoso: destino con 19 de 40 caracteres distintos. Resultado: bloqueado.
> - Orden B, pago legítimo: destino idéntico al registrado. Resultado: validado, pendiente de autorización humana.
>
> **Stack:** React, TypeScript, Vite, Node.js, Fastify, PostgreSQL, Tangem MCP. **[CONFIRMAR con el reporte técnico]**
>
> **Uso de Devin:** **[CONFIRMAR: qué hizo Devin y enlace de evidencia]**
>
> **Alcance honesto:** la demo usa datos ficticios y no mueve fondos reales. La integración con Tangem funciona en modo **[CONFIRMAR: real en red de prueba / simulado]**.
>
> **Equipo:** **[CONFIRMAR nombres]**

**Enlaces:** repo **[CONFIRMAR URL]**, demo o video **[CONFIRMAR]**.

## 3. Sección para el README del repo

Pegar al inicio del README y reemplazar los comandos marcados con los reales.

````markdown
# Bóveda PyME

Verifica el destino de cada pago antes de que salga. Proyecto del Vibeathon DevFest CDMX 2026.

> Demo con datos ficticios. No firma ni envía fondos reales.

## Correr la demo

Requisitos: Node.js [CONFIRMAR versión], PostgreSQL [CONFIRMAR versión].

```bash
git clone [CONFIRMAR URL]
cd [CONFIRMAR carpeta]
cp .env.example .env        # sin credenciales reales
npm install                 # [CONFIRMAR: monorepo o carpetas separadas]
npm run db:seed             # [CONFIRMAR] carga proveedores y órdenes ficticias
npm run dev                 # [CONFIRMAR] frontend en http://localhost:5173
```

## Reproducir las órdenes

| Orden | Cómo | Resultado esperado |
|---|---|---|
| A, pago sospechoso | [CONFIRMAR: ruta o comando] | Estado **Bloqueado**, 19 de 40 caracteres distintos, autorización deshabilitada |
| B, pago legítimo | [CONFIRMAR: ruta o comando] | Estado **Validado**, "Falta autorización humana", sin ejecutar |

## Diseño

La identidad y los componentes visuales están en `design-handoff/`. Ver `design-handoff/README.md`.
````

## 4. Encargo acotado para Devin

Pegar en Devin cuando exista la rama. Reemplazar `<repo>` y `<rama>`.

```text
Revisa la rama <rama> del repo <repo>. No hagas cambios de alcance ni refactors.
Solo estas tres verificaciones, en este orden:

1. Build: instala dependencias y corre el build del frontend y del backend.
   Reporta el comando exacto y si pasó. Si falla, propone el cambio mínimo.
2. Recorridos: sigue la sección "Reproducir las órdenes" del README.
   - Orden A debe terminar en estado Bloqueado y no permitir autorizar.
   - Orden B debe terminar en Validado sin ejecutarse.
   Reporta lo que viste en cada paso.
3. README: confirma que alguien sin contexto puede correr la demo
   siguiendo solo el README. Lista los pasos que faltan o fallan.

Restricciones: no uses claves reales, no firmes ni envíes transacciones,
no modifiques main. Entrega un comentario en el PR con: resultado del build,
resultado de A y B, y correcciones sugeridas como diff.
```

## 5. Lista de cierre (16:30 a 17:00)

- [ ] Rama final en GitHub con SHA anotado
- [ ] Build verde en una máquina limpia
- [ ] Órdenes A y B reproducidas desde el README
- [ ] Banda de "datos ficticios" visible en la demo
- [ ] Sin `.env`, `node_modules`, `dist` ni claves en el repo
- [ ] Acceso de jueces al repo comprobado desde una cuenta ajena
- [ ] Writeup de Kaggle con portada, descripción y enlaces
- [ ] Evidencia de Devin adjunta
