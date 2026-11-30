# T5.4-A — Auditoría de errores HTTP y resiliencia

| Campo | Valor |
|---|---|
| Fase | T5.4-A (solo lectura) |
| Fecha | 2026-11-30 |
| HEAD | `b4d4b058e192266de0ab3ce61967babe8de8ca75` |
| Mensaje | `feat(network): add per-operation HTTP timeouts and log hygiene` |
| Rama | `feature/redesign-ux-ui` |
| T4 | Pausada; no se toca ConnectionService / HTTPS |
| Commit/push | No realizados |
| Artefacto único | Este documento (T4.1 permanece untracked, sin modificar) |

---

## 1. Resumen ejecutivo

Tras T5.3, el transporte tipado es sólido en **timeouts, login, refresh y autoLogin**. El **punto débil** está en la capa de **servicios de negocio**: casi todos interpretan `http.Response` con ramas locales (`200` / `401` → `Exception('SESSION_EXPIRED')` / `500` / `detail`), **sin** pasar por un clasificador HTTP compartido. Códigos como **429, 408, 409, 422, 502, 504** no tienen semántica propia en `ApiClient` ni en la mayoría de servicios.

**AvisosService** re-envuelve *todas* las excepciones en `Exception('…: $e')`, lo que **borra el tipado** `AuthException` (p. ej. `TIMEOUT`) aunque a menudo conserva el substring `SESSION_EXPIRED` para detección legacy.

**HTTP 429:** no reconocido, no se lee `Retry-After`, no hay mensaje UX específico ni backoff (ni automático ni guiado).

**POST inciertos** (marcación, vacaciones, permisos, avisos): tras timeout/red la UI libera el botón y permite reintento inmediato → riesgo de duplicados (alineado con T5.3-R). T5.4 debe centrarse en **UX y tipado de errores**, no en idempotencia de API ni Abortable.

---

## 2. Estado actual de manejo de errores

### 2.1 Capas

| Capa | Responsabilidad actual |
|---|---|
| `ApiClient` | Bearer; **solo** reacciona a **401** (refresh single-flight + 1 reintento); timeouts vía `Future.timeout` → `classifyTransportError`; **devuelve** demás status al caller |
| `auth_failure.dart` | Tipado fuerte para transporte, login y **refresh**; códigos `SESSION_EXPIRED`, `INVALID_CREDENTIALS`, `TIMEOUT`, `STORAGE_UNAVAILABLE` |
| `AuthService` | Login/logout/autoLogin usan clasificadores tipados |
| Servicios negocio | Ramas `statusCode` ad hoc + `Exception` / a veces `SESSION_EXPIRED` texto |
| Pantallas | Detección mixta: `isSessionExpiredError` / `AuthException` / mensajes en SnackBar |

### 2.2 Tipado vs genérico

| Origen | Tipado | Genérico |
|---|---|---|
| Timeout / socket / TLS / ClientException | `AuthException.network` (+ `TIMEOUT`) | — |
| Login 401/403/5xx | `classifyLoginHttpStatus` | Otros 4xx → `application` |
| Refresh 401/403/5xx/4xx | `classifyRefreshHttpStatus` | — |
| JSON inválido en transporte | `application` (`FormatException`) | — |
| 401 en Document/Marcaciones/Vacaciones/Avisos (tras refresh fallido o body) | Texto `SESSION_EXPIRED` | Envuelto a veces en `Exception('Error…: $e')` |
| 404/500 documentos | Mensajes de negocio | Sin `AuthException` |
| 429 / 408 / 409 / 422 / 502 / 504 | — | Cae en `detail` o “Código: N” |
| Parsing JSON en servicios | — | `Exception` / crash path envuelto |

**No existe** el código `TOKEN_EXPIRED` en el cliente (comprobado por búsqueda en `lib/`).

---

## 3. Tabla de códigos HTTP y su tratamiento

| Código | ApiClient | Login (`classifyLoginHttpStatus`) | Refresh (`classifyRefreshHttpStatus`) | Servicios tipicos (Document/Marcaciones/Vacaciones/Avisos) |
|---|---|---|---|---|
| **400** | Pasa al caller | `application` (+ detail) | `application` | Vacaciones: `_lanzarErrorSolicitud` (p. ej. solapes); otros: `detail` genérico |
| **401** | Refresh + 1 retry; si falla → excepción sesión | `INVALID_CREDENTIALS` | `SESSION_EXPIRED` (+ limpia tokens) | Tras respuesta 401: `Exception('SESSION_EXPIRED')` |
| **403** | Pasa al caller | `permission` | `permission` **sin** expirar sesión | Suele ser `detail` genérico (no tipado permission) |
| **404** | Pasa al caller | `application` | `application` | Documentos: vacío/negocio; otros: detail |
| **408** | Pasa al caller | `application` | `application` | Genérico / detail — **sin** mapear a timeout |
| **409** | Pasa al caller | `application` | `application` | Genérico |
| **422** | Pasa al caller | `application` | `application` | Genérico / detail |
| **429** | Pasa al caller | `application` | `application` | Genérico / detail — **sin** Retry-After |
| **500** | Pasa al caller | `server` | `server` (tokens intactos) | Mensaje “Error de procesamiento…” o detail |
| **502/503/504** | Pasa al caller | `server` (5xx) | `server` | A menudo mismo branch que “else” con código, **no** siempre mensaje “servidor no disponible” tipado |
| **TimeoutException** | `TIMEOUT` network | Login: mismo vía catch | Refresh: network, tokens intactos | Si ApiClient lanza tipado, muchos servicios **re-envuelven** y pierden `isTimeout` |
| **SocketException / DNS** | `network` | Idem | Idem | Re-envuelto como “Error de conexión: …” |
| **JSON inválido** | Si ocurre en classify transport | — | Refresh malformado: application, tokens intactos | `json.decode` → catch genérico |

---

## 4. Hallazgos sobre HTTP 429

| Pregunta | Hallazgo | Tipo |
|---|---|---|
| ¿ApiClient reconoce 429? | **No.** Solo trata 401 de forma especial. | Comprobado |
| ¿Extrae `Retry-After`? | **No** hay lectura de headers de rate-limit. | Comprobado |
| ¿Error comprensible tipado? | **No.** Sin código `RATE_LIMITED` / kind dedicado. | Comprobado |
| ¿UI específica? | **No** evidenciada; SnackBar muestra `detail` o mensaje envuelto. | Comprobado / UI |
| ¿Reintentos auto/manual? | **No** auto por 429. Manual = usuario vuelve a pulsar. | Comprobado |
| ¿Servicios lo ignoran? | Lo tratan como error HTTP genérico (rama else / detail). | Comprobado |

**Implicación T5.4-B:** tipar 429 en un clasificador compartido + mensaje UX (“demasiados intentos; espere…”) + opcionalmente mostrar `Retry-After` **sin** backoff automático de POST.

---

## 5. Hallazgos sobre errores de autenticación

### 5.1 Fortalezas (comprobado)

- `AuthException` + `isSessionExpiredError` (tipado + substring legacy).
- Refresh: 401 limpia tokens de la sesión; 5xx/timeout/red **no**.
- Single-flight y A/B intactos (T2.4 / T5.3).
- Login distingue credenciales inválidas vs red vs servidor.
- Pantallas de marcaciones, vacaciones, documentos, gate post-login usan `isSessionExpiredError` o equivalente.

### 5.2 Debilidades (comprobado)

| Hallazgo | Detalle |
|---|---|
| Dualidad tipado / texto | Servicios lanzan `Exception('SESSION_EXPIRED')` en lugar de `AuthException.sessionExpired()`. |
| **AvisosService** | `catch` externo **siempre** envuelve: pierde `AuthException` tipada (TIMEOUT, network). `SESSION_EXPIRED` suele seguir detectándose por substring. |
| **MarcacionesService** | En timeout tipado: no rethrow `AuthException`; envuelve salvo substring SESSION_EXPIRED → UI muestra “Error al registrar marcación: AuthException…”. |
| DocumentService | Rethrow `AuthException` **sí** (mejora T5.3); 401 HTTP sigue siendo texto SESSION_EXPIRED. |
| 403 en negocio | Rara vez `permission`; a menudo detail genérico. |
| Logout | Errores de red ignorados (correcto best-effort); timeout 3 s SessionCleanup. |
| `TOKEN_EXPIRED` | **No existe** en cliente. |

### 5.3 Riesgo potencial

Si un envoltorio eliminara la subcadena `SESSION_EXPIRED` del mensaje, la UI no cerraría sesión. Hoy AvisosService **conserva** el texto anidado; el riesgo es de tipado/UX, no necesariamente de sesión colgada.

---

## 6. Hallazgos por servicio

| Servicio | Patrón | Problemas |
|---|---|---|
| **AuthService** | Tipado bueno | Logout sin tipar errores (aceptable) |
| **VacacionesPermisosService** | 401 texto; 400 solapes tipados por string; catch “Error de conexión: $e”; conteos fallan → 0 silencioso | Pérdida de kind; typos históricos “conexi?n” en algunos throws (encoding); FCM best-effort |
| **MarcacionesService** | 401 texto; else detail; catch envuelve | Timeout tipado degradado; POST marcar vulnerable a reintento |
| **DocumentService** | 401 texto; 404/500 negocio; AuthException rethrow | 429/5xx parciales genéricos; OK para timeout tipado |
| **AvisosService** | 401 texto; catch envuelve **todo** | Peor pérdida de tipado; POST aceptar/visualizado |
| **NotificationService** | Delega FCM register | Errores tragados en registro (by design) |
| **ConnectionService** | Excepciones propias central | Fuera de alcance T5.4 (T4) |

**Inconsistencias transversales**

- Mensajes duplicados (“Error al X: Exception: Error al X…”).
- Capturas `catch (e)` demasiado amplias.
- Códigos HTTP no normalizados → UI no puede ramificar 429 vs 503 vs 422.

---

## 7. Riesgos de operaciones POST

| Operación | Tras timeout/red en cliente | UI actual | Reintento inmediato |
|---|---|---|---|
| **Marcación** | Servidor pudo registrar (T5.3-R) | `_isMarcando = false`; SnackBar error genérico | **Sí** — botón disponible de nuevo |
| **Solicitar vacaciones/permisos** | Idem | `_isLoading = false` en finally; SnackBar | **Sí** |
| **Aprobar/rechazar** | Idem | Pantallas liberan loading | **Sí** |
| **Aceptar / visualizar aviso** | Idem | Gate post-login | **Sí** (flujo) |
| **Login** | No escribe tokens locales | Loader cerrado; mensaje TIMEOUT | Reintento OK (no duplica marcación) |
| **Refresh** | No borra tokens; posible desalineación servidor | Operación original falla como red | Nuevo 401→refresh natural |

**Propuesta UX T5.4-B (sin idempotencia API, sin Abortable):**

1. Mensaje específico en timeout/red tras POST de negocio: *“No se pudo confirmar el resultado. Verifique el estado antes de reintentar.”*
2. Tras timeout de marcación: refrescar `estado-hoy` antes de habilitar de nuevo el botón (si la red lo permite).
3. Tras timeout de solicitud: invitar a abrir “Mis solicitudes” antes de reenviar.
4. No añadir retry automático de POST.

---

## 8. Cobertura actual de tests

| Área | Cubierto | Faltante relevante para T5.4 |
|---|---|---|
| ApiClient refresh / A/B / 5xx | Sí (`api_client_session_test`) | 429, 403 en GET de negocio, headers Retry-After |
| Timeouts | Sí (`api_client_timeout_test`) | Timeout → mensaje UX en pantalla marcación/vacaciones |
| AuthException classify | Sí (`auth_failure_test`) | 429 tipado; login 429 |
| Login/autoLogin | Sí | — |
| Avisos gate | Integración UI | Envoltorio AvisosService no pierde SESSION_EXPIRED / tipado |
| Vacaciones/permisos UI | Pantallas | Clasificación 429; POST timeout UX |
| Marcaciones | Fase69 / presentation | Timeout/red post-marcar + reintento |
| Documentos | Screenshots / empty 404 | 429; AuthException path |

---

## 9. Problemas por criticidad

### Alto

| ID | Tipo | Problema |
|---|---|---|
| E1 | Comprobado (flujo) | POST marcación/vacaciones/permisos/avisos: timeout → UI permite reintento → duplicados posibles |
| E2 | Comprobado | Sin política 429 (ni tipado ni UX ni Retry-After) |

### Medio

| ID | Tipo | Problema |
|---|---|---|
| E3 | Comprobado | AvisosService envuelve todas las excepciones → pierde `AuthException` tipada |
| E4 | Comprobado | Servicios negocio no usan clasificador HTTP compartido (403/5xx/429 inconsistentes) |
| E5 | Comprobado | Dualidad `Exception('SESSION_EXPIRED')` vs `AuthException.sessionExpired()` |
| E6 | Potencial | Refresh timeout vs rotación servidor (T5.3-R R2) |

### Bajo

| ID | Tipo | Problema |
|---|---|---|
| E7 | Comprobado | Mensajes anidados “Error al…: Exception: …” |
| E8 | Comprobado | 408 no mapeado a semántica de timeout |
| E9 | Informativo | Encoding “conexi?n” en algunos throws de vacaciones |

---

## 10. Propuesta de alcance T5.4-B

**Incluir**

1. Clasificador HTTP compartido (p. ej. `classifyApiHttpStatus`) usado por ApiClient opcionalmente *o* por servicios: 401→sesión, 403→permission, 429→rate limit (+ leer `Retry-After` si existe), 5xx→server, 4xx→application con detail.
2. Código estable `RATE_LIMITED` (o similar) + `userFacingMessage`.
3. Corregir **AvisosService** (y alinear Marcaciones/Vacaciones): rethrow `AuthException` / `isSessionExpiredError` sin envolver.
4. Migrar lanzamientos `SESSION_EXPIRED` texto → `AuthException.sessionExpired()` donde sea seguro.
5. UX POST incierto: mensajes + (marcación) revalidar estado antes de rehabilitar botón; sin idempotency-key backend.
6. Tests: 429 (+ header), AvisosService no pierde tipado, marcación timeout no se confunde con credenciales.

**Excluir explícitamente**

- Idempotencia / cambios de contrato API.
- Abortable / cancelación de transporte.
- Reintentos automáticos (POST o 429 backoff loop).
- T4 / HTTPS / ConnectionService.
- Cambios a TokenStorage, single-flight, A/B.

---

## 11. Archivos candidatos a modificar en T5.4-B

| Archivo | Motivo |
|---|---|
| `lib/core/auth/auth_failure.dart` | 429 / rate limit tipado; mensajes |
| `lib/core/network/api_client.dart` | Opcional: exposición de status tipado; **sin** alterar refresh A/B |
| `lib/data/services/avisos_service.dart` | Dejar de envolver AuthException |
| `lib/data/services/marcaciones_service.dart` | Tipado + rethrow AuthException |
| `lib/data/services/vacaciones_permisos_service.dart` | Tipado consistente |
| `lib/data/services/document_service.dart` | 429/5xx tipados (ya OK en AuthException timeout) |
| `lib/features/marcaciones/presentation/marcaciones_screen.dart` | UX post-timeout |
| `lib/features/vacaciones/presentation/solicitar_vacaciones_screen.dart` | UX post-timeout |
| `lib/features/permisos/presentation/solicitar_permiso_screen.dart` | Idem |
| `lib/features/auth/presentation/post_login_gate_screen.dart` / avisos UI | Mensajes tipados |
| Tests bajo `test/auth/`, `test/marcaciones/`, `test/avisos/`, `test/vacaciones/` | Cobertura T5.4 |

**No tocar en T5.4-B (salvo necesidad justificada):** TokenStorage, SessionCleanup, ConnectionService, MarcacionSecurityGuard, DeviceTokenStorage, T4.1 doc.

---

## Confirmaciones

- Auditoría solo lectura de código/tests.
- Único archivo creado: este informe.
- T4.1 no modificado.
- Sin commit ni push.

**Fin T5.4-A — pendiente revisión antes de T5.4-B.**
