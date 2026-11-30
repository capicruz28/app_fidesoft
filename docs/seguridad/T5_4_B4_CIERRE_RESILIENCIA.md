# T5.4-B4 — Cierre de resiliencia (auditoría, regresión y validación)

| Campo | Valor |
|---|---|
| Fase | T5.4-B4 |
| Fecha | 2026-11-30 |
| Alcance | Validación integrada B1–B3 + correcciones mínimas demostradas |
| Commit/push | **No** realizados |
| T6 | No iniciado |

---

## 1. Auditoría integrada B1–B3

### Clasificador y transporte (B1)

| Chequeo | Estado |
|---|---|
| 401 API → sesión; login → credenciales; refresh → sesión | OK |
| 403 → permission, no logout | OK |
| 408 → TIMEOUT | OK |
| 429 → RATE_LIMITED; Retry-After opcional (UTC, case-insensitive) | OK |
| 5xx → server; tokens intactos en refresh | OK |
| 400/409/422 conservan detail | OK |
| ApiClient pasa headers a refresh; AuthService a login | OK |
| Single-flight / A/B / un solo retry 401 | Intactos (suites verdes) |

### Servicios (B2)

| Chequeo | Estado |
|---|---|
| Avisos / Marcaciones / Vacaciones rethrow `AuthException` | OK |
| Headers → `retryAfter` en 429 | OK |
| Solapes vacaciones preservados | OK |
| DocumentService 401 tipado | OK |
| DocumentService 404/500 de negocio sin clasificador completo | Limitación conocida (B2 L1); fuera de ampliación B4 |

### POST inciertos (B3)

| Chequeo | Estado |
|---|---|
| Sin reintentos POST automáticos | OK |
| Diálogo canónico + conservación de formularios | OK |
| Loading liberado antes del diálogo (sin spinner eterno) | OK |
| Aprobar solo `A` / rechazar solo `R` | OK |
| Aviso: visualizado no bloqueante; PDF intacto | OK |

---

## 2. Defectos corregidos en B4

### D1 — Confirmación de creación con estado `A` (vacaciones/permisos)

- **Hallazgo:** B3 aceptaba `P` o `A` como confirmación del POST de creación, sin indicador contractual de auto-aprobación.
- **Riesgo:** Un `A` previo/ajeno podría marcar éxito falso.
- **Corrección:** `uncertain_operation.dart` — solo estado **`P`** confirma creación.
- **Prueba:** `estado A no confirma creación`.

### D2 — Marcación: GET sin hora desbloqueaba reintento inmediato

- **Hallazgo:** Tras timeout, un `estado-hoy` sin hora liberaba el CTA (fallo “definitivo” implícito), incompatible con consistencia eventual.
- **Corrección:** Mantener `_esperaConfirmacion` tras GET sin hora; salida vía “Actualizar estado”. Si la segunda consulta sigue sin hora → aviso de precaución y desbloqueo controlado (no SnackBar de fallo).
- **Archivo:** `marcaciones_screen.dart`.

### Cobertura añadida

- Retry-After case-insensitive (`RETRY-AFTER` / `retry-after`).
- Regresión match: estado `A` → `none`.

---

## 3. Archivos tocados en B4

| Archivo | Motivo |
|---|---|
| `lib/core/network/uncertain_operation.dart` | Solo `P` confirma create |
| `lib/features/marcaciones/presentation/marcaciones_screen.dart` | Consistencia eventual |
| `test/core/uncertain_operation_test.dart` | Regresión D1 |
| `test/auth/auth_failure_test.dart` | Headers case-insensitive |
| `docs/seguridad/T5_4_B4_CIERRE_RESILIENCIA.md` | Este informe |

No se modificaron TokenStorage, SessionCleanup, ConnectionService, MarcacionSecurityGuard, DeviceTokenStorage, backend ni `pubspec.yaml`.

---

## 4. Pruebas ejecutadas

| Lote | Resultado |
|---|---|
| B1+B2+B3 + remember-me + session_cleanup + login + session/timeout | **123** passed (pre-fix audit) |
| Tras D1/D2 | Tests focalizados OK |
| `flutter test` (suite completa) | **569** passed |

Regresión T2.4 / T3.2 / T5.3: single-flight, A/B, refresh 429/5xx/timeout sin borrar tokens, Recordarme, timeouts — verdes.

---

## 5. Análisis estático / build / install

| Comando | Resultado |
|---|---|
| `flutter analyze` | **137** issues — casi todos `info` `deprecated_member_use` (material); ~+5 vs ~132 previos por archivos UI nuevos de B3 (mismo tipo de aviso). **0 errores / 0 warnings de lógica nueva**. |
| `git diff --check` | Limpio |
| `flutter build apk --debug` | OK |
| `adb install -r` | Success (sin uninstall / sin wipe de datos) |
| Arranque | `am start` → proceso `com.fidesoft.app` activa |

---

## 6. Riesgos técnicos pendientes

| ID | Riesgo | Mitigación actual |
|---|---|---|
| R1 | Consistencia eventual marcación (POST OK, GET aún vacío) | Bloqueo + Actualizar; aviso si sigue vacío |
| R2 | Paginación mis-solicitudes (page 1/20) | Match único estricto; página llena → ambiguo |
| R3 | `pendiente=false` en avisos no prueba causalidad única | Documentado; solo GET de verificación |
| R4 | DocumentService: 429/408 no tipados en todas las ramas 404/500 | Residual B2; no ampliado en B4 |
| R5 | `Future.timeout` no cancela I/O (T5.3-R) | UX POST incierta; Abortable fuera de alcance |

---

## 7. Limitaciones que requieren backend

1. Idempotency-key / request-id en POST de marcación y solicitudes.
2. Indicador contractual de auto-aprobación (si aplica) para no confundir con `A` histórico.
3. Endpoint o query “¿esta solicitud ya existe?” por huella de fechas (evitar dependencia de paginación).
4. `Retry-After` documentado en contratos de rate-limit.
5. Confirmación explícita de aceptación de aviso (no solo ausencia de pendiente).

---

## 8. Recomendaciones antes de usuarios de prueba

1. Probar en red lenta/timeout forzado: marcación, vacaciones, permiso, aprobar, aceptar aviso.
2. Verificar que el diálogo de resultado no confirmado aparece y que **no** se duplica el POST al pulsar de nuevo sin verificar.
3. Confirmar Recordarme y refresh tras idle (T2.4/T3.2).
4. No exigir HTTPS aún (T4 pausada); anotar entorno de prueba.
5. Coordinar con backend los ítems §7 si se observan duplicados reales en campo.

---

## Confirmaciones

- T5.4-B4 completado (validación + 2 correcciones mínimas + tests).
- Sin commits ni push.
- Sin T6 ni cambios de contrato/backend.
- Working tree sigue con B1–B4 locales pendientes de commit autorizado.

**Fin T5.4-B4 — pendiente revisión.**
