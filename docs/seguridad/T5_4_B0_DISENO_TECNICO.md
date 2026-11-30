# T5.4-B0 — Diseño técnico (errores HTTP, tipado y POST inciertos)

| Campo | Valor |
|---|---|
| Fase | T5.4-B0 (solo diseño) |
| Fecha | 2026-11-30 |
| HEAD base | `b4d4b058e192266de0ab3ce61967babe8de8ca75` |
| Rama | `feature/redesign-ux-ui` |
| Entrada | `docs/seguridad/T5_4_A_AUDITORIA_ERRORES_RESILIENCIA.md` |
| Salida | Este documento |
| Implementación | **No autorizada aún** |

Leyenda: **[C]** comprobado en código · **[P]** propuesto en este diseño.

---

## 1. Arquitectura propuesta

### 1.1 Principio

Ampliar el clasificador ya existente en `auth_failure.dart` **sin** crear un segundo sistema de errores y **sin** cambiar el contrato de `ApiClient._send` respecto a refresh/401.

```
[Http Response / Exception]
        │
        ├─ Timeout / Socket / TLS ──► classifyTransportError  [C]
        ├─ Login status ───────────► classifyLoginHttpStatus  [C] (+ 429 [P])
        ├─ Refresh status ─────────► classifyRefreshHttpStatus [C] (+ 429 [P], sin borrar tokens)
        └─ Negocio (servicios) ────► classifyApiHttpStatus     [P] NUEVO
                                              │
                                              ▼
                                        AuthException
                                   (RATE_LIMITED, permission,
                                    server, application, session…)
```

**[C]** Hoy `ApiClient` solo tipifica transporte y el flujo 401→refresh single-flight→1 reintento; el resto de status se **devuelve** al servicio.

**[P]** Los servicios de negocio dejan de interpretar status con ramas ad hoc para 401/403/429/5xx y delegan en `classifyApiHttpStatus` (+ detail del body). Errores funcionales 400/409/422 siguen siendo `application` **conservando el `detail` del backend**.

### 1.2 Extensiones a `AuthException` **[P]**

| Campo / API | Propósito |
|---|---|
| `static const rateLimitedCode = 'RATE_LIMITED'` | Código estable |
| `bool get isRateLimited` | `code == rateLimitedCode` |
| `Duration? retryAfter` | Normalización de `Retry-After` (null si ausente/inválido) |
| `factory AuthException.rateLimited({…})` | `kind: network` o `application` — **recomendación:** `kind: network` no; usar **`kind: application`** con código propio, o introducir `AuthFailureKind.rateLimit` solo si no rompe switches existentes. **Preferido sin enum nuevo:** `kind: application` + `code: RATE_LIMITED` + `statusCode: 429`. |
| `userFacingMessage` | Mensaje 429 (con/sin espera conocida) |

No inventar `retryAfter` cuando el header no exista o no se pueda parsear.

### 1.3 `Retry-After` — formato y normalización **[P]** (RFC 9110 §10.2.3)

El header puede ser:

1. **Delta-seconds:** entero no negativo (p. ej. `120`) → `Duration(seconds: n)`.
2. **HTTP-date:** fecha IMF-fixdate (p. ej. `Wed, 21 Oct 2015 07:28:00 GMT`) → `DateTime.parse`/HTTP-date → `Duration` = `until.difference(DateTime.now().toUtc())`; si ya pasó → `Duration.zero` o null (tratar como “sin espera útil”).

Función propuesta:

```dart
/// Devuelve null si el header falta, está vacío o no es interpretable.
Duration? parseRetryAfterHeader(String? raw, {DateTime? nowUtc});
```

Reglas:

- No inventar valores por defecto (ni 60 s ni backoff).
- Si ambos formatos fallan → `null`.
- `AuthException.rateLimited(retryAfter: parsed)` solo si `parsed != null`; si no, `retryAfter` queda null y el mensaje es genérico.

### 1.4 `classifyApiHttpStatus` **[P]**

Firma propuesta:

```dart
AuthException classifyApiHttpStatus(
  int statusCode, {
  String? detail,
  Map<String, String>? headers,
});
```

Comportamiento (matriz §2). Extrae `Retry-After` solo en 429 (case-insensitive en map de headers de `package:http`).

**Integración con login/refresh sin duplicar:**

- Extraer helper interno `_classifyCommonHttp(...)` usado por login, refresh y API para **403 / 408 / 429 / 5xx**.
- Mantener reglas específicas:
  - Login 401 → `INVALID_CREDENTIALS` **[C]**
  - Refresh 401 → `SESSION_EXPIRED` + limpieza en ApiClient **[C]**
  - Refresh 403 → permission **sin** expirar **[C]**
  - API 401 → `sessionExpired` (el servicio lanza; ApiClient ya intentó refresh)

**ApiClient:** **no** lanza automáticamente en 429. Sigue devolviendo `Response`. **No** altera single-flight ni el reintento 401. **[P]** Opcional mínimo: documentar que los headers de la respuesta llegan intactos a los servicios.

### 1.5 Preservación en servicios **[P]**

Patrón de catch unificado:

```dart
} on AuthException {
  rethrow;
} catch (e) {
  if (isSessionExpiredError(e)) rethrow;
  // reglas de negocio locales (p. ej. SOLICITUD_FECHAS_SOLAPADAS)
  throw Exception('…'); // solo envoltorios no tipados residuales
}
```

Migración segura de `throw Exception('SESSION_EXPIRED')` → `throw AuthException.sessionExpired(statusCode: 401)` **solo** en ramas que hoy ya significan 401 tras fallo de auth (no en 403/400 de negocio).

Helper opcional (mismo archivo o pequeño util):

```dart
Never throwForHttpResponse(http.Response response, {required String fallback});
```

parsea `detail` del JSON si existe y llama a `classifyApiHttpStatus`.

---

## 2. Matriz de errores HTTP

| Status | Clasificador destino | `code` / `kind` | Detail backend | Retry-After | Notas |
|---|---|---|---|---|---|
| 400 | `application` | — | **Conservar** | — | Solapes vacaciones: seguir detectando `SOLICITUD_FECHAS_SOLAPADAS` **[C]** |
| 401 (API) | `sessionExpired` | `SESSION_EXPIRED` | opcional | — | Tras refresh fallido o body 401 |
| 401 (login) | `invalidCredentials` | `INVALID_CREDENTIALS` | sí | — | Sin cambio semántico **[C]** |
| 401 (refresh) | `sessionExpired` | `SESSION_EXPIRED` | — | — | Limpia tokens **[C]** |
| 403 | `permission` | — | preferir detail | — | **No** sesión expirada **[C]/[P]** |
| 404 | `application` | — | sí / mensajes negocio docs | — | Documentos mantienen vacío 404 **[C]** |
| 408 | `network` + `TIMEOUT` **o** `application` con status 408 | `TIMEOUT` recomendado | sí | — | Alinear semántica a timeout **[P]** |
| 409 | `application` | — | **Conservar** | — | Conflicto de negocio |
| 422 | `application` | — | **Conservar** | — | Validación |
| 429 | `rateLimited` | `RATE_LIMITED` | sí si hay | parsear si existe | **Sin** retry auto **[P]** |
| 500–599 | `server` | — | sí | — | Tokens intactos en refresh **[C]** |
| TimeoutException | `network` | `TIMEOUT` | — | — | **[C]** |
| SocketException | `network` | — | — | — | **[C]** |
| JSON inválido | `application` | — | — | — | **[C]** transporte |

---

## 3. Archivos exactos a modificar

### Implementación (cuando se autorice T5.4-B)

| Archivo | Cambio | Subfase |
|---|---|---|
| `lib/core/auth/auth_failure.dart` | `RATE_LIMITED`, `retryAfter`, `parseRetryAfterHeader`, `classifyApiHttpStatus`, mensajes; alinear login/refresh 429/408 | B1 |
| `lib/data/services/avisos_service.dart` | Rethrow tipado; 401→`AuthException.sessionExpired`; status vía clasificador | B2 |
| `lib/data/services/marcaciones_service.dart` | Idem | B2 |
| `lib/data/services/vacaciones_permisos_service.dart` | Idem + no envolver sesión/timeout; conservar solapes; corregir catch en solicitar/aprobar | B2 |
| `lib/data/services/document_service.dart` | Migrar 401 textual → `AuthException.sessionExpired`; clasificar 429/5xx en ramas else (ya rethrow AuthException **[C]**) | B2 |
| `lib/features/marcaciones/presentation/marcaciones_screen.dart` | Flujo POST incierto + revalidación `estado-hoy` | B3 |
| `lib/features/vacaciones/presentation/solicitar_vacaciones_screen.dart` | Flujo POST incierto + Mis solicitudes | B3 |
| `lib/features/permisos/presentation/solicitar_permiso_screen.dart` | Idem permisos | B3 |
| `lib/features/vacaciones/presentation/aprobar_solicitud_dialog.dart` | Mensaje seguro ± revalidación opcional | B3 |
| `lib/features/avisos/presentation/aviso_pendiente_screen.dart` | Timeout aceptar → reconsultar pendiente | B3 |
| `lib/features/auth/presentation/post_login_gate_screen.dart` | Solo si hace falta tipar mensajes RATE_LIMITED/TIMEOUT (menor) | B3 |
| Helper UI opcional | p. ej. `lib/core/ui/uncertain_result_dialog.dart` o método en `AppDialogs` si ya existe patrón | B3 |

### Tests

| Archivo | Subfase |
|---|---|
| `test/auth/auth_failure_test.dart` | B1 / B4 |
| Nuevo: `test/auth/classify_api_http_status_test.dart` (o sección en auth_failure_test) | B1 |
| Nuevo o ampliar: `test/avisos/avisos_service_error_test.dart` | B2 / B4 |
| Nuevo o ampliar: `test/marcaciones/marcaciones_service_error_test.dart` | B2 / B4 |
| Ampliar: tests pantalla marcaciones / solicitar vacaciones-permiso | B3 / B4 |
| Regresión: `test/auth/api_client_session_test.dart`, `api_client_timeout_test.dart`, `session_cleanup_test.dart`, `login_screen_test.dart` | B4 |

### No tocar **[C]/restricción

`TokenStorage`, `SessionCleanup`, `ConnectionService`, `MarcacionSecurityGuard`, `DeviceTokenStorage`, APIs backend, `pubspec.yaml`, T4 / HTTPS, T4.1 doc.

`ApiClient` refresh single-flight / A/B: **sin cambios de comportamiento**. Solo se tocaría si hiciera falta un test harness; preferible **0 diffs** en la lógica 401.

---

## 4. Flujo detallado de cada operación POST

### 4.1 Registrar marcación

| Ítem | Valor |
|---|---|
| Endpoint **[C]** | `POST /marcaciones/marcar` |
| Pantalla **[C]** | `marcaciones_screen.dart` → `_ejecutarMarcacion` |
| Loading **[C]** | `_isMarcando` (CTA deshabilitado mientras true) |
| Timeout / socket hoy **[C]** | ApiClient lanza `AuthException` TIMEOUT/network → servicio envuelve → UI: `_isMarcando=false` + SnackBar genérico; **no** revalida antes de rehabilitar |
| Verificación éxito hoy **[C]** | Solo respuesta 200/201 del POST; luego `_cargarEstadoActual()` |
| GET de verificación **[C]** | `GET /marcaciones/estado-hoy` (`obtenerEstadoHoy`); claves `'01'..'04'` |

**UX propuesta [P]**

1. Detectar error de transporte / timeout (`AuthException.isTimeout` o `kind == network`) **después** de haber llamado a `marcar` (no tras fallos previos de biometría/GPS — esos no son “resultado incierto del servidor”).
2. Mantener bloqueo de CTA (`_isMarcando == true`) y mostrar estado “Verificando marcación…”.
3. Invocar `_cargarEstadoActual()` / `obtenerEstadoHoy`.
4. Si la clave del `tipo.id` intentado aparece en el mapa de horas → tratar como **éxito** (SnackBar éxito + UI actualizada).
5. Si la clave **no** aparece → diálogo modal (no solo SnackBar) con mensaje §5 + botón “Entendido”; **entonces** `_isMarcando = false`.
6. Si la revalidación también falla por red → mismo diálogo + CTA secundario “Actualizar estado” que solo hace GET `estado-hoy` (sin repetir POST).
7. **No** modificar `MarcacionSecurityGuard`.

---

### 4.2 Solicitar vacaciones

| Ítem | Valor |
|---|---|
| Endpoint **[C]** | `POST /vacaciones/solicitar` (`tipo_solicitud: 'V'`) |
| Pantalla **[C]** | `solicitar_vacaciones_screen.dart` → `_enviarSolicitud` |
| Loading **[C]** | `_isLoading` (finally lo pone false) |
| Timeout hoy **[C]** | Catch genérico SnackBar `Error: $e`; botón se rehabilita |
| Éxito hoy **[C]** | 200/201 → modelo; pop `true` |
| GET verificación **[C]** | `GET /vacaciones/mis-solicitudes` (`misSolicitudesVacaciones`) |

**UX propuesta [P]**

1. En timeout/network tras POST: mantener loading o pasar a “Verificando…”.
2. Consultar `misSolicitudesVacaciones` (página 1 suficiente).
3. Buscar match heurístico **seguro**: `tipoSolicitud == 'V'`, mismas `fechaInicio`/`fechaFin` (día), estado `P` (u `A` si el backend auto-aprueba — **[P]** aceptar P o A).
4. Match → SnackBar éxito + `Navigator.pop(true)` (como hoy).
5. Sin match → diálogo §5 + acción “Ver mis solicitudes” (navegar a `MisSolicitudesScreen` sin reenviar POST) + dejar el formulario; rehabilitar envío solo tras cerrar el diálogo, con el texto de precaución visible.
6. **No** cambiar reglas de solapamiento ni duplicar el POST automáticamente.

**Limitación [P]:** latencia de indexación o paginación podría ocultar la solicitud nueva → falso “no confirmado”. Se documenta; el CTA a Mis solicitudes mitiga.

---

### 4.3 Solicitar permiso

| Ítem | Valor |
|---|---|
| Endpoint **[C]** | `POST /vacaciones/solicitar` (`tipo_solicitud: 'P'`) |
| Pantalla **[C]** | `solicitar_permiso_screen.dart` → `_enviarSolicitud` |
| Loading **[C]** | `_isLoading` |
| GET verificación **[C]** | `misSolicitudesPermisos()` → filtra `tipo == 'P'` sobre mis-solicitudes |

**UX [P]:** Análoga a vacaciones; match por fechas (± hora_inicio/hora_fin si modo horas) y `codigoPermiso` si está en el modelo.

---

### 4.4 Aprobar / rechazar solicitudes

| Ítem | Valor |
|---|---|
| Endpoints **[C]** | `POST /vacaciones/aprobar/{id}` · `POST /vacaciones/rechazar/{id}` |
| UI **[C]** | `aprobar_solicitud_dialog.dart` → `_procesarAccion`; lista en `pendientes_aprobar_screen.dart` |
| Loading **[C]** | `_isLoading` en diálogo; en error se pone false y SnackBar |
| GET posibles **[C]** | `GET /vacaciones/solicitud/{id}` · `GET /vacaciones/pendientes-aprobar` · `GET /vacaciones/aprobaciones/{id}` |

**UX propuesta [P]**

1. Preferir revalidación: `obtenerSolicitud(id)` — si `estado` ya no es `P` → éxito (`pop(true)`).
2. Alternativa: recargar `pendientesAprobar()` y comprobar que el `id` ya no está.
3. Si la revalidación no es concluyente (red) → **solo** diálogo §5; **no** afirmar “aprobación falló” ni “aprobación OK”; dejar `_isLoading = false`; el padre puede refrescar la lista.
4. Limitación: sin cambio de contrato no hay idempotency-key; el mensaje seguro es obligatorio cuando el GET no confirma.

---

### 4.5 Aceptar / visualizar avisos

| Operación | Endpoint **[C]** | UI **[C]** | Loading | GET verificación **[C]** |
|---|---|---|---|---|
| Visualizado | `POST /avisos/ap/visualizado` | `aviso_pendiente_screen` `_abrirPdfYMarcarVisualizado` | error no bloquea PDF **[C]** | `GET /avisos/ap/pendiente` (débil para “ya visualizado”) |
| Aceptar | `POST /avisos/ap/aceptar` | `_grabar` / `_isSaving` | error en `_error` | `obtenerAvisoPendiente()` — `pendiente != true` ⇒ aceptado |

**UX propuesta [P]**

- **Visualizado:** mantener política no bloqueante **[C]**. En timeout: mensaje suave opcional; no forzar reintento POST; el usuario puede abrir el PDF igual. Limitación: no hay GET “¿visualizado?” dedicado fiable más allá del pendiente.
- **Aceptar:** en timeout/network → reconsultar `obtenerAvisoPendiente()`. Si ya no hay pendiente → `pop(true)` (éxito). Si sigue pendiente → diálogo §5; `_isSaving = false`; no auto-POST.
- Gate (`post_login_gate_screen`): sigue usando `isSessionExpiredError`; con B2 tipado, `AuthException` TIMEOUT no debe forzar logout **[C]** política T2.3-D.

---

## 5. Mensajes UX propuestos

### 5.1 Resultado incierto (obligatorio en B3) **[P]**

Texto canónico:

> No se pudo confirmar el resultado de la operación. Verifique su estado antes de volver a intentarlo.

Presentación: **diálogo modal** (título + cuerpo + acciones), no únicamente SnackBar.

Acciones por flujo:

| Flujo | Acciones sugeridas |
|---|---|
| Marcación | Entendido · Actualizar estado |
| Vacaciones / permiso | Entendido · Ver mis solicitudes |
| Aprobar/rechazar | Entendido (lista se refresca al volver) |
| Aceptar aviso | Entendido · Reintentar verificación (solo GET pendiente) |

### 5.2 Rate limit **[P]**

- Con `retryAfter`: *“Demasiadas solicitudes. Intente de nuevo en N segundos.”* (N = `retryAfter.inSeconds`, mínimo 1 si Duration > 0).
- Sin `retryAfter`: *“Demasiadas solicitudes. Espere un momento e intente de nuevo.”*

Sin countdown automático obligatorio en B; opcional deshabilitar botón N segundos **solo si** `retryAfter != null` (no es backoff de red; es UX local).

### 5.3 Otros (reutilizar / alinear) **[C]**+[P]

- Timeout genérico GET: mensajes actuales de `userFacingMessage` **[C]**.
- Sesión: mensaje existente de expiración **[C]**.
- Solape vacaciones: copy actual de pantallas **[C]** — no diluir.

---

## 6. Pruebas necesarias

### 6.1 Clasificación (B1)

| Caso | Expectativa |
|---|---|
| 429 sin header | `isRateLimited`, `retryAfter == null`, mensaje genérico |
| 429 `Retry-After: 30` | `retryAfter == 30s` |
| 429 `Retry-After: <HTTP-date futuro>` | Duration ≈ delta |
| 429 header basura | `retryAfter == null` (no inventar) |
| 403 | `permission`, no sessionExpired |
| 408 | tipado timeout/network acordado |
| 400 con detail solape | sigue siendo application / excepción de solape en servicio |
| 500 | `server` |
| Login 429 | RATE_LIMITED, no INVALID_CREDENTIALS |
| Refresh 429 | RATE_LIMITED, **tokens no borrados** (regresión T2.4) |

### 6.2 Preservación tipado (B2)

| Caso | Expectativa |
|---|---|
| AvisosService + `AuthException.timeout` desde ApiClient mock | misma instancia/tipo hacia arriba; no `Exception('Error al…: AuthException…')` |
| Avisos 401 | `AuthException.sessionExpired` / `isSessionExpiredError` |
| Marcaciones `marcar` timeout | rethrow AuthException |
| Vacaciones `solicitar*` timeout | no envolver en solo “Error de conexión” tipado perdido |
| Document 401 | sessionExpired tipado; AuthException transport rethrow (ya **[C]**) |

### 6.3 POST + revalidación (B3)

| Caso | Expectativa |
|---|---|
| Marcación: POST timeout + estado-hoy con hora en tipo | UI éxito; no diálogo incierto |
| Marcación: POST timeout + estado-hoy sin hora | diálogo §5; CTA no reenvía POST solo |
| Vacaciones: POST timeout + mis-solicitudes con match | pop éxito |
| Vacaciones: POST timeout + sin match | diálogo + no segundo POST automático |
| Permiso: análogo | idem |
| Aprobar: POST timeout + solicitud ya no P | pop true |
| Aprobar: POST timeout + GET falla | diálogo seguro |
| Aviso aceptar: timeout + pendiente false | pop true |

### 6.4 Regresión T2.4 / T3.2 (B4)

| Suite | Qué no debe romperse |
|---|---|
| `api_client_session_test` | Single-flight, aislamiento A/B, 401 retry, 5xx refresh sin borrar |
| `api_client_timeout_test` | Timeouts tipados; refresh timeout no borra tokens |
| `session_cleanup_test` / login Recordarme | T3.2: cleanup no destruye Recordarme indebidamente |
| `login_screen_test` | Recordarme no prellena password; mensajes login |

Ejecutar esas suites en CI/local al cerrar B4.

---

## 7. Riesgos y limitaciones

| ID | Tipo | Descripción | Mitigación de diseño |
|---|---|---|---|
| R1 | Potencial | POST ya aplicado en servidor; revalidación GET aún no refleja | Mensaje incierto + CTA de consulta; no auto-retry |
| R2 | Potencial | Match heurístico en mis-solicitudes (fechas) ambiguo si hay varias | Preferir match estricto fecha+tipo; si >1 match, tratar como confirmado con cautela o incierto |
| R3 | Comprobado | `Future.timeout` no cancela I/O (T5.3-R) | Fuera de alcance; UX asume posible éxito silencioso |
| R4 | Potencial | Deshabilitar botón N s por Retry-After puede frustrar si reloj cliente mal | Solo si header parseado; mensaje textual siempre |
| R5 | Comprobado | Avisos visualizado no tiene GET “visualizado” | Mensaje suave; no bloquear PDF |
| R6 | Potencial | Ampliar `AuthException` rompe `switch` exhaustivos si se añade kind | Preferir `code` sin nuevo enum |
| R7 | Comprobado | Vacaciones catch envuelve 401 en “Error de conexión” | B2 rethrow obligatorio |
| R8 | Restricción | Sin idempotencia API | Solo UX |

---

## 8. Secuencia de implementación por subfases

| Subfase | Contenido | Criterio de salida |
|---|---|---|
| **B1** | `auth_failure.dart`: RATE_LIMITED, parse Retry-After, `classifyApiHttpStatus`, login/refresh 429/408; tests unitarios clasificador | Tests B1 verdes; ApiClient refresh intacto |
| **B2** | Avisos / Marcaciones / Vacaciones / Document: rethrow + 401 tipado + uso clasificador en no-2xx; sin cambiar firmas públicas | Tests B2; gate sesión sigue funcionando |
| **B3** | UX POST incierto (diálogos + revalidaciones GET); mensajes rate-limit en pantallas clave | Flujos §4; sin MarcacionSecurityGuard |
| **B4** | Tests pantalla/servicio restantes + batería regresión T2.4/T3.2/timeouts | Suites §6.4 verdes |

Orden estricto B1 → B2 → B3 → B4. No mezclar Abortable, backoff HTTP, ni cambios T4.

---

## 9. Criterios de aceptación

1. Existe código `RATE_LIMITED` y clasificación 429 con `Retry-After` opcional **sin** inventar valores.
2. 403 / 408 / 429 / 5xx diferenciados en el clasificador compartido; 400/409/422 conservan detail de negocio.
3. `ApiClient` refresh single-flight y reintento 401 **sin** cambio de comportamiento observable.
4. AvisosService (y Marcaciones/Vacaciones) **no** envuelven `AuthException`; sesión tipada reconocible.
5. Tras timeout de marcación, la UI revalida `estado-hoy` **antes** de rehabilitar la acción de marcar; diálogo canónico si no confirma.
6. Tras timeout de solicitar vacaciones/permiso, se ofrece verificación vía Mis solicitudes / match GET; **sin** reenvío automático.
7. Aprobaciones y avisos: revalidación cuando el GET exista; si no, solo mensaje seguro.
8. Cero reintentos automáticos de POST y cero backoff de librería.
9. Tests §6 implementados y verdes; regresión T2.4/T3.2 OK.
10. Sin modificar TokenStorage, SessionCleanup, ConnectionService, MarcacionSecurityGuard, DeviceTokenStorage, contratos backend, ni T4.

---

## Confirmaciones B0

- Documento de diseño únicamente; **sin** cambios Dart/tests/deps.
- Sin commit ni push.
- Pendiente **revisión y autorización** explícita antes de B1.

**Fin T5.4-B0.**
