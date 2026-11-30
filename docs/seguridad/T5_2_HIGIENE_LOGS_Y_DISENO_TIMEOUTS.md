# T5.2 — Higiene de logs y diseño de timeouts

| Campo | Valor |
|---|---|
| Fase | T5.2 |
| Fecha | 2026-11-30 |
| Base | T5.1 (`docs/seguridad/T5_1_AUDITORIA_TIMEOUTS_COMUNICACIONES.md`) |
| Rama | `feature/redesign-ux-ui` |
| Commit/push | **No realizados** |

**Alcance de código:** solo higiene de logs. **No** se implementaron timeouts. **No** se modificó `ApiClient`, autenticación, refresh, contratos API, AndroidManifest, Info.plist, MarcacionSecurityGuard, DeviceTokenStorage, TokenStorage ni SessionCleanup.

---

## 1. Archivos modificados

| Archivo | Cambio |
|---|---|
| `lib/data/services/vacaciones_permisos_service.dart` | Eliminación de `print` sensibles / ruido; catches silenciosos donde solo se devolvía 0 |
| `lib/features/vacaciones/presentation/solicitar_vacaciones_screen.dart` | Eliminación de `print` con detalle de excepción al cargar saldo |
| `lib/data/services/auth_service.dart` | `debugPrint` de auto-login sin volcar `$e`; eliminación de logs de `esAprobador` |
| `docs/seguridad/T5_2_HIGIENE_LOGS_Y_DISENO_TIMEOUTS.md` | Este informe (nuevo) |

**No modificado:** `ApiClient`, `ConnectionService`, manifiestos, dependencias, tests (salvo el efecto de correr la suite).

---

## 2. Logs eliminados y motivo

### `vacaciones_permisos_service.dart`

| Antes | Motivo |
|---|---|
| `print('Respuesta completa: $decoded')` | Volcaba JSON de solicitudes (PII / datos de negocio) en release |
| `print('Tipo de respuesta: …')` / claves `items` / runtimeType | Ruido de depuración; podía filtrar forma del payload |
| `print('Error en misSolicitudesVacaciones: $e')` | Detalle de excepción potencialmente sensible |
| `print` en conteos pendientes (3 métodos) | Excepciones en consola sin valor operativo |
| `print('Error en pendientesAprobar: $e')` | Idem |
| `print('Token FCM … para $codigoTrabajador')` | Identificador de trabajador en logs |
| `print` de `detail` / error al registrar FCM | Detalle de API / excepción |

Comportamiento funcional preservado: mismos retornos `[]` / `0`, mismos `throw`, registro FCM sigue siendo best-effort sin abortar el flujo. El mensaje de formato inesperado en mis-solicitudes ya no incluye `Detalle: $e` (solo texto genérico).

### `solicitar_vacaciones_screen.dart`

| Antes | Motivo |
|---|---|
| `print('Error al cargar saldo: $e')` | Excepción en consola; la UI ya muestra mensaje genérico |

### `auth_service.dart`

| Antes | Motivo |
|---|---|
| `debugPrint('Error en auto-login: $e')` | Podía volcar causa de red/auth; ahora mensaje genérico bajo `kDebugMode` |
| Logs de presencia de token / `es_aprobador` / status / `$e` en `esAprobador()` | Ruido y señal de rol; lógica de retorno intacta |

### Conservados a propósito (fuera del riesgo T5.1 prioritario)

- `debugPrint` de `NotificationService`, `SessionCleanup`, `SessionCoordinator`, `AppBootstrap` (ya genéricos o sin tokens; varios con comentario de no loguear FCM).
- No se tocó `ApiClient` (no había logs).

**Política aplicada:** nunca access/refresh/password/Authorization/respuestas completas/documentos.

---

## 3. Matriz definitiva de timeouts propuesta (diseño T5.3 — **no implementada**)

Evaluada contra el código actual (`package:http`, sin Dio):

| Tipo de operación | Timeout propuesto | Estado actual | Notas de diseño |
|---|---:|---|---|
| Login de trabajador (`AuthService.login` / `_rawPost`) | **20 s** | Sin timeout app | Alinear UX con ConnectionService |
| Refresh token (`ApiClient._performRefresh`) | **15 s** | Sin timeout | Evitar bloquear single-flight indefinidamente |
| API estándar GET/POST/DELETE vía `ApiClient` | **30 s** | Sin timeout | Default para vacaciones, avisos, permisos, etc. |
| Operaciones de marcación (vía mismo `ApiClient`) | **30 s** | Sin timeout | Misma clase que API estándar salvo que backend pida más |
| Documentos PDF/Base64 (`DocumentService` → `ApiClient.get`) | **90 s** | Sin timeout | Payloads grandes; timeout **por operación**, no global ciego |
| Resolución central (`ConnectionService`) | **20 s** (conservar) | Ya `_timeout = 20s` + `connectionTimeout` | No cambiar en T5.3 salvo regresión |
| Logout remoto | **3 s** (conservar) | `SessionCleanup` ya aplica `.timeout(3s)` | No cambiar |

### Cómo aplicar con `package:http` (sin Dio)

1. Envolver el `Future` de la solicitud:
   `await _client.get(...).timeout(duration)`.
2. Capturar `TimeoutException` y mapear con `classifyTransportError` → `AuthFailureKind.network` (ya contempla `TimeoutException` en `auth_failure.dart`).
3. Preferible API en `ApiClient` del estilo:
   - timeout por defecto 30 s en `_dispatch` / `_send`;
   - parámetro opcional `Duration? timeout` en `get`/`post`/`delete` para documentos (90 s) u overrides;
   - refresh con 15 s en el `post` de `_performRefresh`;
   - login: `.timeout(20s)` en `_rawPost` o en la llamada de login.
4. **No** introducir reintentos automáticos de POST.
5. **No** borrar tokens ante timeout/red (misma regla que 5xx/transporte en T2.4).
6. UI: asegurar cierre de `showAppBlockingLoader` / `_isLoading` en `catch` de timeout (login y marcaciones ya tienen patrones de cierre; validar en T5.3).

Constantes sugeridas (ubicación futura, p. ej. `ApiClient` o `lib/core/network/http_timeouts.dart`):

```dart
// Diseño únicamente — no existe aún en el árbol de producción T5.2
class HttpTimeouts {
  static const login = Duration(seconds: 20);
  static const refresh = Duration(seconds: 15);
  static const standard = Duration(seconds: 30);
  static const documents = Duration(seconds: 90);
  // central: ConnectionService._timeout (20s) — no mover sin necesidad
  // logout: SessionCleanup 3s — conservar
}
```

---

## 4. Preparación de pruebas para T5.3

| Caso | Objetivo |
|---|---|
| HTTP que nunca responde | Mock `http.Client` con `Completer` pendiente → `TimeoutException` / `AuthException.network` |
| Timeout en login | Loader cerrado; SnackBar de red; sin tokens escritos |
| Timeout en refresh | Tokens **conservados**; no `sessionExpired` por solo timeout |
| Timeout en GET normal | Error de red tipado; UI lista recupera `_isLoading` |
| Timeout en documentos (90 s o mock acelerado) | Mismo clasificador; no logout |
| Timeout no borra tokens | Assert `TokenStorage` access/refresh intactos |
| Error de red no provoca logout | Regresión T2.4 |
| Loaders se cierren | Login + marcaciones entry + pantallas con diálogo bloqueante |

Tests actuales de `api_client_session_test` / autoLogin deben seguir verdes (sin cambiar política de refresh).

---

## 5. Pruebas ejecutadas en T5.2 y resultados

| Comando | Resultado |
|---|---|
| `flutter test` | **502 passed** |
| `flutter analyze` | Exit 0 — 132 issues previos (infos/warnings deprecación); **sin errores nuevos** atribuibles a T5.2 |
| `git diff --check` | OK (solo avisos CRLF de working copy en Windows) |

Diff de producción T5.2: 3 archivos Dart (`auth_service`, `vacaciones_permisos_service`, `solicitar_vacaciones_screen`), −44 / +15 líneas netas de limpieza. `docs/` sin seguimiento (T4.1 + T5.1 + T5.2). Sin cambios de contratos ni de caminos HTTP.

---

## 6. Riesgos pendientes (para T5.3+)

- Ausencia de timeouts en `ApiClient` / login / documentos (T5-H3) — **sigue abierta**.
- Reintento POST tras refresh (T5-H4) — sin cambio; no introducir más retries.
- HTTP en APIs cliente / ATS iOS (T4) — fuera de T5.2.
- Algunos `throw Exception('… $e')` aún pueden llevar detalle al SnackBar de negocio — mejora de mensajes tipados diferible a T5.4.
- `debugPrint` restantes en notificaciones/bootstrap: bajo riesgo; revisar solo si CI exige cero logs.

---

## 7. Confirmaciones

- [x] No se modificó autenticación ni lógica de refresh.
- [x] No se modificaron contratos API ni URLs.
- [x] No se alteraron conexiones HTTP actuales ni se impuso HTTPS.
- [x] No se modificó `ApiClient` (no era necesario para logs).
- [x] No se tocaron MarcacionSecurityGuard, DeviceTokenStorage, TokenStorage, SessionCleanup.
- [x] No se agregaron dependencias.
- [x] Timeouts **no** implementados (solo diseño).
- [x] Sin commit ni push.

---

## 8. Siguiente paso

Tras revisión humana de este informe y del diff de logs → **T5.3**: implementar matriz de timeouts en `ApiClient` + login + documentos, con tests listados en §4, preservando T2.4.
