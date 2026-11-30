# T5.1 — Auditoría de timeouts y seguridad de comunicaciones

| Campo | Valor |
|---|---|
| Fase | T5.1 (solo lectura) |
| Fecha | 2026-11-30 |
| Proyecto | Fidesoft Mobile |
| Rama | `feature/redesign-ux-ui` |
| HEAD observado | `65bd370a6b772ada40000391348da25730e51deb` |
| Working tree al auditar | Solo `docs/` sin seguimiento (T4.1 + este informe); sin cambios de producción |
| Stack | Flutter / Dart; dependencia HTTP: `http: ^1.1.0` (`pubspec.yaml`). **No** hay dependencia `dio` |

**Restricciones respetadas:** no se modificó código, configuración, timeouts, autenticación, interceptores, AndroidManifest, iOS ATS, MarcacionSecurityGuard, DeviceTokenStorage, contratos API ni T4; no commits ni push.

**Contexto T4 (limitación explícita):** la migración del resolver central y el HTTPS en APIs de producción de clientes están en pausa. Las API de clientes de producción usan **HTTP** hoy. Esta auditoría **no** recomienda imponer HTTPS obligatorio ni bloquear esas conexiones en la fase actual.

Leyenda de hallazgos: **Comprobado** = evidencia en código; **Potencial** = riesgo plausible sin prueba en runtime; **Recomendación** = mejora futura sin implementación aquí.

---

## 1. Inventario de clientes HTTP y servicios

### 1.1 Clientes HTTP en el proyecto

| Mecanismo | Ubicación | Tipo | Observaciones |
|---|---|---|---|
| `package:http` → `http.Client` estático | `lib/core/network/api_client.dart` | Cliente compartido de la app autenticada | Único punto para casi todas las APIs de tenant |
| `package:http` → `http.post` / `AuthService._rawPost` | `lib/data/services/auth_service.dart` | Cliente ad hoc (o inyectado en tests) | Login, logout; **sin** pasar por `_send`/refresh de `ApiClient` |
| `HttpClient` + `IOClient` | `lib/core/config/connection_service.dart` | Cliente por operación (crear/cerrar) | Solo servidor central; timeouts propios |
| Dio | — | **No usado** | No aparece en `pubspec.yaml` ni en `lib/` |

No existen interceptores Dio. El “interceptor” funcional de auth es la lógica interna de `ApiClient._send` (Bearer + refresh ante 401).

### 1.2 Servicios y cliente que usan

| Servicio | Archivo | Cliente | Endpoints / rol (resumen) |
|---|---|---|---|
| `ApiClient` | `lib/core/network/api_client.dart` | `http.Client` estático | GET/POST/DELETE + refresh `POST /auth/refresh/` |
| `AuthService` | `lib/data/services/auth_service.dart` | `_rawPost`/`http.post` para login/logout; `ApiClient` para `/auth/me/`, change-password, etc. | Autenticación y perfil |
| `ConnectionService` | `lib/core/config/connection_service.dart` | `IOClient(HttpClient)` | Central: login sistema + `/conexion/buscar` |
| `VacacionesPermisosService` | `lib/data/services/vacaciones_permisos_service.dart` | `ApiClient` | Vacaciones, permisos, conteos, FCM `POST /notificaciones/registrar-token` |
| `MarcacionesService` | `lib/data/services/marcaciones_service.dart` | `ApiClient` | Verificar/registrar dispositivo, estado, historial, marcar |
| `DocumentService` | `lib/data/services/document_service.dart` | `ApiClient` | Boletas, CTS, certificados, reglamentos, avisos empresa (PDF en Base64 JSON) |
| `AvisosService` | `lib/data/services/avisos_service.dart` | `ApiClient` | Aviso pendiente / visualizado / aceptar |
| `NotificationService` | `lib/core/services/notification_service.dart` | No HTTP directo; delega en `VacacionesPermisosService.registrarTokenDispositivo` vía `ApiClient` | FCM + registro backend |

### 1.3 Duplicación

- **Duplicado parcial de transporte:** login/logout usan `http` directo; el resto de APIs autenticadas usan `ApiClient`. Comprobado.
- **Duplicado de manejo de errores:** cada servicio interpreta `statusCode` y lanza `Exception('SESSION_EXPIRED')` o mensajes propios; auth tipado vive en `auth_failure.dart` pero no todos los servicios lo usan. Comprobado.
- No hay segunda implementación paralela de un mismo endpoint de negocio con otro stack HTTP.

---

## 2. Configuración actual de timeouts

### 2.1 Valores encontrados (solo los presentes en código)

| Ámbito | Parámetro | Valor | Archivo |
|---|---|---|---|
| `ConnectionService` | `_timeout` aplicado con `.timeout(...)` a login central y buscar | `Duration(seconds: 20)` | `connection_service.dart` |
| `ConnectionService` | `HttpClient.connectionTimeout` | igual a `_timeout` (20 s) | idem |
| `ConnectionService` | `HttpClient.idleTimeout` | `Duration(seconds: 10)` | idem |
| `SessionCleanup` | `auth.logout().timeout(...)` | `Duration(seconds: 3)` | `session_cleanup.dart` |
| `AppBootstrap` | espera Firebase (no HTTP de negocio) | default `Duration(seconds: 15)` | `app_bootstrap.dart` |
| `MarcacionSecurityGuard` | `timeLimit` biometría (no HTTP) | `Duration(seconds: 15)` | `marcacion_security_guard.dart` |

### 2.2 Lo que **no** existe

| Concepto típico (p. ej. Dio) | En Fidesoft Mobile |
|---|---|
| `connectTimeout` / `receiveTimeout` / `sendTimeout` globales en `ApiClient` | **No definidos** |
| Timeout en `AuthService.login` / `_rawPost` | **No** |
| Timeout en `AuthService.logout` (más allá del wrapper de SessionCleanup) | **No** en el método; SessionCleanup sí limita a 3 s |
| Timeout en `ApiClient.get/post/delete` y refresh | **No** |
| Timeout específico para descargas PDF / Base64 | **No** |

`package:http` no expone la tríada connect/receive/send como Dio. Sin `.timeout` en el `Future`, la solicitud depende del comportamiento del SO / socket subyacente (sin valor documentado en este repo).

### 2.3 Razonabilidad por tipo de operación (análisis)

| Operación | Timeout actual | Evaluación |
|---|---|---|
| Resolución central (login sistema + buscar) | 20 s por cada hop | Razonable para red móvil; Comprobado |
| Login usuario tenant | Sin timeout app | **Riesgo:** loader bloqueante puede quedar indefinido si el socket no falla; Potencial |
| Refresh token | Sin timeout app | Potencial hang en cola single-flight; Potencial |
| GET listas (vacaciones, historial, etc.) | Sin timeout | Medio: pantallas con `_isLoading` pueden quedar largas; Potencial |
| POST marcación / solicitudes | Sin timeout | Medio: UX + posible reintento manual del usuario; Potencial |
| Documentos PDF Base64 (payloads grandes) | Sin timeout | **Alto impacto UX** si el servidor tarda o la red es lenta; Potencial hang; Comprobado ausencia de timeout |
| Logout remoto | 3 s en SessionCleanup | Adecuado (best-effort); Comprobado |

**Conclusión:** no conviene un único timeout global. Sí hace falta, en fases futuras, timeouts **por clase de operación** (auth corta, API estándar, documentos largos), sin tocar comportamiento ahora.

---

## 3. Análisis de reintentos y refresh

### 3.1 Reintentos automáticos genéricos

- **No** hay reintentos por timeout, 5xx o pérdida de red en `ApiClient` ni en servicios. Comprobado.
- Único reintento automático: **un** reintento de la petición original tras refresh exitoso por **401**. Comprobado en `ApiClient._send` (`retried` flag).

### 3.2 Refresh ante 401 (T2.4)

Comportamiento comprobado en `api_client.dart`:

- Single-flight por `failedAccessToken` (`_refreshCompleter` / `_refreshOwnerAccessToken`).
- Aislamiento A/B: no sobrescribe ni limpia tokens de otra sesión (`_storageStillOwnsSession`, `_clearTokensIfStillSameSession`).
- Refresh **no** pasa por `_send` (evita bucles).
- 401 en refresh → `sessionExpired` y limpieza condicionada; 5xx → `server` **sin** borrar tokens; 403 → permission **sin** sesión expirada automática (`classifyRefreshHttpStatus`).

**Recomendación:** preservar estas protecciones en cualquier mejora de timeouts/reintentos.

### 3.3 POST/PUT y duplicación

- Métodos mutadores vía `ApiClient.post`: marcaciones (`marcar`, `registrarDispositivo`), vacaciones/permisos (crear/aprobar), avisos (visualizado/aceptar), change-password, registro FCM. Comprobado.
- Tras 401, `ApiClient` **reenvía el mismo POST** con el nuevo access. Comprobado.
- **Riesgo potencial de duplicado:** si el servidor procesó el POST pero la app solo vio fallo de auth/red y luego reintenta tras refresh, podría duplicar efectos (marcación, solicitud). No hay idempotency-key en el cliente. Clasificación: **Potencial / Medio–Alto** según endpoint.
- No hay PUT en servicios inventariados.

### 3.4 429 y 5xx

- **429:** ninguna rama específica en `lib/`. Se trata como error genérico del servicio (`detail` o mensaje con código). Comprobado.
- **5xx:** `AuthService.autoLogin` / `classifyRefreshHttpStatus` / `classifyLoginHttpStatus` distinguen server; varios servicios (`DocumentService`, etc.) mapean 500 a mensajes genéricos. Sin reintento automático. Comprobado.

### 3.5 Recuperación de conexión

- No hay cola offline ni retry al recuperar red. Comprobado por ausencia.
- Splash `temporarilyUnavailable` conserva tokens y ofrece reintento de autoLogin (UX de sesión, no de HTTP genérico).

---

## 4. Auditoría TLS/SSL

| Control | Estado | Evidencia |
|---|---|---|
| `HttpOverrides` global | **No encontrado** en `lib/` | Grep sin matches de producción |
| `badCertificateCallback` | **No** en `ConnectionService` ni `ApiClient` | Validación de certificados del sistema por defecto en HTTPS |
| Aceptación explícita de certs inválidos | **No** | — |
| Android cleartext | `android:usesCleartextTraffic="true"` | `AndroidManifest.xml` — permite HTTP (alineado con APIs cliente actuales) |
| `network_security_config.xml` | **No** existe | — |
| iOS ATS (`NSAppTransportSecurity`) | **No** declarado en `ios/Runner/Info.plist` | ATS por defecto = HTTPS; **HTTP de clientes puede fallar en iOS** hasta excepción ATS o HTTPS (limitación T4 / plataforma) |
| Certificate pinning | **No** | — |
| Central | HTTPS `AppConfig.urlCentral` | Comprobado |
| APIs cliente producción | HTTP (contexto de negocio T4 en pausa) | No inventar hosts; política actual debe preservarse en T5 |

**Riesgos reales sin cambiar política ahora:**

- Tráfico tenant en HTTP: exposición en redes no confiables (**Alto**, conocido, mitigación = T4 futuro).
- iOS vs Android: divergencia cleartext (**Alto** si se prueba iOS contra HTTP).
- Sin pinning: MitM en HTTPS central si el dispositivo confía en CA falsa (**Potencial / Medio** en dispositivo comprometido).

---

## 5. Seguridad de tokens y datos en comunicaciones

### 5.1 Controles positivos (comprobados)

- Access/refresh vía `TokenStorage` / Secure Storage (T3.2).
- `NotificationService` documenta explícitamente no loguear el token FCM en varios puntos; access se obtiene de `TokenStorage` sin imprimirlo.
- `AuthException.userFacingMessage` evita volcar stacks al usuario en login.
- Login no persiste contraseña (`saved_clave` eliminado).

### 5.2 Problemas comprobados de logging

| Ubicación | Qué registra | Riesgo |
|---|---|---|
| `vacaciones_permisos_service.dart` | `print('Respuesta completa: $decoded')` y claves/items | **PII / datos de negocio en consola**; `print` también en release |
| Idem | `print` de errores y conteos | Ruido; posible detalle de API |
| Idem | `print('Token FCM registrado... para $codigoTrabajador')` | Identificador de trabajador en logs |
| `solicitar_vacaciones_screen.dart` | `print('Error al cargar saldo: $e')` | Puede incluir mensaje de excepción |
| `auth_service.dart` | `debugPrint('Error en auto-login: $e')` | En debug; si `$e` trajera detalle de red, acotado a debug |

No se encontró `print`/`debugPrint` del access JWT ni del password de login en claro. Comprobado por búsqueda orientada (Authorization se asigna a headers sin log).

### 5.3 Errores HTTP y datos sensibles

- Varios servicios propagan `body['detail']` del backend al `Exception` y a veces a UI. **Potencial** filtrado de mensajes internos del servidor si el API no sanitiza `detail`.
- `DocumentService` / listados no loguean Base64 completo (bien); el riesgo es memoria/CPU por JSON grande, no log.

---

## 6. Matriz de errores y comportamiento

| Escenario | Comportamiento observado | ¿Centralizado? |
|---|---|---|
| Sin Internet / DNS / connection refused | `classifyTransportError` → `AuthFailureKind.network` si la excepción llega tipada (login, ApiClient catch de transporte) | Parcial: auth sí; servicios de negocio suelen envolver en `Exception('Error al …: $e')` |
| Timeout | Solo si hay `TimeoutException` (ConnectionService 20 s; logout 3 s). ApiClient **no** genera timeout propio | Parcial |
| Servidor no disponible / 5xx | Login/refresh clasifican `server`; DocumentService 500 genérico; otros servicios mensaje/`detail` | No uniforme |
| 401 en API autenticada | ApiClient intenta refresh + 1 retry; si sigue 401, servicio lanza `SESSION_EXPIRED` o AuthException | Híbrido (ApiClient + string legacy) |
| 403 | Refresh: permission sin logout forzado; login: permission; servicios varios: `detail` genérico | Parcial |
| 404 | Mensajes de negocio (RUC, documentos); no sesión | Por servicio |
| 429 | Sin manejo específico | No |
| JSON inválido | `FormatException` → application en classifyTransport; muchos servicios fallan en `json.decode` y envuelven | Parcial |
| Descarga/PDF interrumpida | Misma petición GET sin timeout; error genérico al fallar decode/red | Por servicio |
| Splash red caída con tokens | `temporarilyUnavailable`, tokens intactos | Auth centralizado |
| Login | SnackBar con `userFacingMessage`; cierra loader en catch | UI login |

**Hallazgo comprobado:** manejo de errores **no está unificado**. Coexisten `AuthException` tipada y `Exception('SESSION_EXPIRED')` por texto (`isSessionExpiredError`).

**AvisosService:** el `catch` externo re-envuelve **todas** las excepciones (incluido el `SESSION_EXPIRED` interno) en un nuevo `Exception('Error al …: $e')`. La detección por substring suele seguir funcionando, pero se pierde tipado. Comprobado.

---

## 7. Riesgos clasificados

### Crítico

| ID | Tipo | Descripción |
|---|---|---|
| — | — | En el alcance T5 (timeouts/comunicaciones **sin** reabrir H02 de credenciales centrales) no se eleva un crítico nuevo de timeout. H02 permanece documentado en T4.1 y fuera de cambios T5. |

### Alto

| ID | Tipo | Descripción |
|---|---|---|
| T5-H1 | Comprobado + contexto | Tráfico de APIs cliente en **HTTP** (política actual T4); datos de sesión Bearer viajan sin TLS en esos hosts |
| T5-H2 | Comprobado / plataforma | iOS sin excepción ATS + clientes HTTP: riesgo de fallo total de API tenant en iOS |
| T5-H3 | Comprobado | Ausencia de timeout en `ApiClient` / login / documentos → loaders bloqueantes pueden no terminar si el socket no falla |
| T5-H4 | Potencial | Reintento automático de **POST** tras refresh 401 puede duplicar marcaciones/solicitudes si el servidor no es idempotente |

### Medio

| ID | Tipo | Descripción |
|---|---|---|
| T5-M1 | Comprobado | `print` de respuestas completas y códigos de trabajador en `VacacionesPermisosService` |
| T5-M2 | Comprobado | Manejo de errores fragmentado; 429 sin política |
| T5-M3 | Comprobado | Login/logout fuera de `ApiClient` (dos caminos HTTP) |
| T5-M4 | Potencial | `detail` de backend expuesto al usuario en varios flujos |
| T5-M5 | Comprobado | Android `usesCleartextTraffic=true` amplio (necesario hoy; superficie si alguna URL maliciosa se persistiera — ver T4) |

### Bajo

| ID | Tipo | Descripción |
|---|---|---|
| T5-L1 | Comprobado | `debugPrint` de errores de autoLogin / FCM / SessionCleanup (acotado o genérico) |
| T5-L2 | Potencial | PDF Base64 en memoria: presión en dispositivos bajos (no es fuga de red, es rendimiento) |
| T5-L3 | Informativo | Sin certificate pinning en central HTTPS |

### Impacto funcional (comunicaciones)

| Efecto | ¿Puede ocurrir? | Evidencia |
|---|---|---|
| Pantalla / diálogo bloqueante indefinido | Potencial | `showAppBlockingLoader` + HTTP sin timeout (login, marcaciones entry) |
| Loading permanente en listas | Potencial | `_isLoading` depende de Future sin timeout |
| Solicitudes duplicadas | Potencial | Retry POST post-refresh; también doble tap UI (parcialmente mitigado con flags `isLoading` en varias pantallas) |
| Cierre de sesión innecesario | Mitigado en refresh 5xx/red | T2.4; autoLogin `temporarilyUnavailable` |
| Pérdida de datos de formulario | Potencial | Si hay timeout/hang y el usuario mata la app a mitad de solicitud |
| Descargas incompletas | Potencial | GET documento sin timeout ni reanudación |
| Fallos silenciosos | Comprobado parcial | Registro FCM traga errores (`catch` sin rethrow); conteos con `print` y retorno defensivo en algunos métodos |

---

## 8. Mejoras recomendadas (sin implementar en T5.1)

1. **Timeouts por clase** en `ApiClient` (p. ej. estándar 15–30 s; documentos 60–120 s) mediante `.timeout` en el `Future` de `_dispatch`, mapeando a `classifyTransportError` — **sin** un único valor global ciego.
2. Timeout explícito en `AuthService.login` / refresh alineado con UX de login.
3. **No** añadir retry automático de POST/PUT; si se necesita resiliencia, solo GET idempotentes o idempotency keys acordadas con backend.
4. Sustituir `print` de respuestas por `debugPrint` condicionado o eliminar; nunca volcar body completo.
5. Unificar errores de servicios hacia `AuthException` / `isSessionExpiredError` tipado; corregir `AvisosService` para no envolver `SESSION_EXPIRED` innecesariamente.
6. Política explícita 429 (mensaje usuario + backoff manual, sin retry ciego de POST).
7. Cuando T4 retome HTTPS: quitar dependencia de cleartext y alinear ATS iOS; **no** en T5.
8. Evaluar indicadores no bloqueantes o timeout de UI que cierren `showAppBlockingLoader` ante `TimeoutException`.

---

## 9. Archivos que eventualmente necesitarían modificarse

| Archivo | Motivo futuro |
|---|---|
| `lib/core/network/api_client.dart` | Timeouts por operación; política de no-retry POST |
| `lib/data/services/auth_service.dart` | Timeout login/logout; menos `debugPrint` sensibles |
| `lib/core/auth/auth_failure.dart` | Posible código `TIMEOUT` / 429 tipado |
| `lib/data/services/vacaciones_permisos_service.dart` | Eliminar `print` de cuerpos; errores tipados |
| `lib/data/services/document_service.dart` | Timeout largo + errores tipados |
| `lib/data/services/marcaciones_service.dart` | Errores tipados; idempotencia coordinada con API |
| `lib/data/services/avisos_service.dart` | No envolver SESSION_EXPIRED |
| `lib/features/auth/presentation/login_screen.dart` | UX timeout (solo si cambia contrato de errores) |
| `lib/core/widgets/app_loading.dart` | Opcional: helper de loader con techo de tiempo |
| Tests bajo `test/auth/`, `test/**` | Cobertura timeouts / no-retry POST |

**Fuera de alcance de cambios T5 salvo decisión explícita posterior:** `AndroidManifest.xml`, Info.plist ATS, `ConnectionService` (T4), `MarcacionSecurityGuard`, `DeviceTokenStorage`, TokenStorage/SessionCleanup (salvo timeouts de logout ya existentes).

---

## 10. Propuesta de implementación por etapas

| Etapa | Contenido | No hacer |
|---|---|---|
| **T5.2** | Inventario cerrado + diseño de timeouts por clase + eliminación de `print` sensibles | Cambiar HTTP→HTTPS; tocar T4 |
| **T5.3** | Implementar timeouts en `ApiClient` + login; tests de `TimeoutException` → mensaje red; cierre de loaders | Retry automático POST |
| **T5.4** | Unificar errores de servicios (SESSION_EXPIRED tipado); mensaje 429; revisión POST tras refresh con backend (idempotencia) | Rotar secretos centrales |
| **Post-T4** | HTTPS clientes + ATS iOS + reducir cleartext Android | — |

Cada etapa debe preservar single-flight y aislamiento A/B de refresh (T2.4).

---

## 11. Pruebas necesarias para validar cada mejora

| Mejora | Pruebas sugeridas |
|---|---|
| Timeout ApiClient | Mock `http.Client` que no completa; expect `AuthFailureKind.network` / mensaje usuario; tokens intactos en GET |
| Timeout login | Loader se cierra; SnackBar de red; no tokens escritos |
| Timeout documentos | Valor más alto; fallo controlado sin freeze de UI |
| No retry POST indebido | Tras 401+refresh, documentar 1 solo reintento; contrato backend de idempotencia para `marcar` |
| Refresh 5xx | Sin logout (regresión T2) |
| Logs | Grep CI: prohibir `print('Respuesta completa` / no loguear Bearer |
| 429 | Respuesta mock → mensaje claro, sin bucle |
| Regresión HTTP cliente | Android contra API HTTP real de prueba (T4 pausado: no forzar HTTPS) |
| iOS | Documentar resultado real con HTTP (ATS) como smoke previo a T4 |

---

## 12. Limitaciones pendientes de T4

1. Resolver central sin credenciales embebidas (H02) — **no** abordado en T5.
2. HTTPS en APIs de producción de clientes — **en pausa**; T5 no debe bloquear HTTP.
3. Validación/allowlist de `base_url_cliente` — aplazada con T4.
4. Posible excepción ATS iOS o migración HTTPS — decisión de plataforma/negocio pendiente.
5. Rotación del secreto de sistema central — fuera de T5.

---

## Apéndice A — Diagrama simplificado de caminos HTTP

```mermaid
flowchart LR
  subgraph central [Servidor central HTTPS]
    CS[ConnectionService IOClient + timeout 20s]
  end
  subgraph tenant [API cliente HTTP o HTTPS]
    AC[ApiClient http.Client sin timeout]
    AS[AuthService http.post login/logout]
  end
  Login[LoginScreen] --> CS
  Login --> AS
  Splash[Splash autoLogin] --> AC
  Services[Vacaciones Marcaciones Documentos Avisos FCM] --> AC
  AC -->|401| Refresh[POST /auth/refresh/]
  Refresh -->|OK| AC
```

---

## Apéndice B — Confirmación de no modificación

- No se modificó código de producción ni tests.
- No se modificó configuración Android/iOS ni dependencias.
- No se cambiaron timeouts, autenticación ni contratos API.
- No se ejecutaron migraciones.
- **No se realizó commit ni push.**
- Único entregable nuevo: este archivo `docs/seguridad/T5_1_AUDITORIA_TIMEOUTS_COMUNICACIONES.md`.

---

**Fin del informe T5.1.**
