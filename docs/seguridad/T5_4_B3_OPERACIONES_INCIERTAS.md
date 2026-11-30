# T5.4-B3 — Protección de operaciones POST con resultado incierto

| Campo | Valor |
|---|---|
| Fase | T5.4-B3 |
| Fecha | 2026-11-30 |
| Diseño | `docs/seguridad/T5_4_B0_DISENO_TECNICO.md` |
| Predecesores | B1 clasificador · B2 servicios |
| Commit/push | **No** realizados |
| Siguiente | B4 (pendiente autorización) |

---

## 1. Archivos modificados / creados

| Archivo | Rol |
|---|---|
| `lib/core/network/uncertain_operation.dart` | **Nuevo** — detección transporte, match solicitudes, verify decisión |
| `lib/core/widgets/uncertain_result_dialog.dart` | **Nuevo** — diálogo canónico |
| `lib/features/marcaciones/presentation/marcaciones_screen.dart` | Revalidación `estado-hoy` |
| `lib/features/vacaciones/presentation/solicitar_vacaciones_screen.dart` | Match mis-solicitudes |
| `lib/features/permisos/presentation/solicitar_permiso_screen.dart` | Match permisos |
| `lib/features/vacaciones/presentation/aprobar_solicitud_dialog.dart` | GET solicitud/{id} |
| `lib/features/avisos/presentation/aviso_pendiente_screen.dart` | GET pendiente tras aceptar |
| Tests `test/core/uncertain_*`, vacaciones timeout, aprobar, avisos | Cobertura B3 |

Sin cambios en MarcacionSecurityGuard, TokenStorage, SessionCleanup, ConnectionService, DeviceTokenStorage, ApiClient refresh, backend, `pubspec.yaml`.

---

## 2. Estrategia por operación

### Marcación — `POST /marcaciones/marcar`

1. Solo tras POST enviado: timeout/red → mantener bloqueo + “Verificando…”.
2. `GET /marcaciones/estado-hoy`.
3. Si clave `01`–`04` del tipo intentado tiene hora → éxito.
4. Si GET OK sin hora → diálogo; se puede reintentar con precaución.
5. Si GET falla → diálogo + CTA “Actualizar estado” (solo GET); **no** habilitar marcación como fallo definitivo (`_esperaConfirmacion`).

### Vacaciones — `POST /vacaciones/solicitar` (`V`)

1. `GET /vacaciones/mis-solicitudes` (page 1, limit 20).
2. Confirmación **solo** con exactamente 1 match: tipo `V`, fechas calendario exactas, estado `P` o `A`.
3. 0 matches, >1 match, página llena (≥20) sin match único, o GET fallido → diálogo + “Ver mis solicitudes”; **formulario conservado**; **sin 2º POST**.

### Permisos — mismo POST (`P`)

Igual, más `codigoPermiso` y horas HH:mm si aplica. La página cruda (no solo filtro P) alimenta la detección de paginación.

### Aprobar / rechazar

1. `GET /vacaciones/solicitud/{id}`.
2. Aprobar confirmado solo si estado `A`; rechazar solo si `R`.
3. `P`, conflicto (`A`/`R`/`N` distinto a la acción) o GET fallido → diálogo; sin re-POST.

### Aceptar aviso — `POST /avisos/ap/aceptar`

1. `GET /avisos/ap/pendiente`.
2. `pendiente != true` → éxito (contrato: no hay aviso pendiente).
3. Sigue pendiente → diálogo; “Verificar de nuevo” = solo GET.
4. **Visualizado** permanece no bloqueante; PDF sin cambios.

---

## 3. Criterios de confirmación y ambigüedad

| Caso | Resultado |
|---|---|
| Exactamente 1 match preciso | Confirmado |
| Varios matches | Ambiguo → diálogo |
| Página ≥ limit sin match único | Ambiguo (paginación) |
| GET verificación falla | Incierto (no “falló el POST”) |
| Estado decisión ≠ acción esperada | No éxito |

---

## 4. Mensajes / UI

- Título: *Resultado no confirmado*
- Cuerpo: *No se pudo confirmar el resultado de la operación. Verifique su estado antes de volver a intentarlo.*
- Detalle: la operación **pudo** haberse registrado.
- Loading liberado **antes** del diálogo (evita spinner infinito).
- Doble pulsación bloqueada mientras loading/verificación/`_esperaConfirmacion`.

---

## 5. Pruebas y validación

| Check | Resultado |
|---|---|
| Tests unitarios match/verify/dialog | OK |
| Vacaciones timeout confirmado / ambiguo / GET fail | OK |
| Aprobar/rechazar uncertain | OK |
| Aviso accept uncertain | OK |
| `flutter test` | **567** passed |
| Analyze archivos B3 | Infos `material` preexistentes + avisos menores estilo; **0 errores** |
| `git diff --check` | Limpio |
| APK debug + `adb install -r` | OK |
| Arranque | `com.fidesoft.app` pid activo |

Analyze proyecto completo: siguen ~132 infos preexistentes (material deprecated); no se introdujeron errores nuevos de análisis.

---

## 6. Limitaciones (backend / contrato)

| ID | Limitación |
|---|---|
| L1 | `mis-solicitudes` solo page 1: solicitudes antiguas empujan fuera del match |
| L2 | Estado `A` en create se acepta como confirmación (posible auto-aprobación); no hay flag contractual |
| L3 | Aviso `pendiente=false` no prueba causalidad única de *esta* aceptación |
| L4 | Marcación: widget E2E con GPS/biometría no automatizado; lógica cubierta vía helper + flujos UI de vacaciones/avisos/aprobación |
| L5 | Sin idempotency-key: la mitigación es UX + GET, no deduplicación servidor |

---

## Confirmaciones

- Solo B3 (sobre working tree B1+B2 sin commit).
- Sin commit ni push.
- **No se inicia B4** hasta autorización.

**Fin T5.4-B3.**
