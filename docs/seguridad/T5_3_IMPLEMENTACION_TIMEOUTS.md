# T5.3 — Implementación controlada de timeouts HTTP

| Campo | Valor |
|---|---|
| Fase | T5.3 |
| Fecha | 2026-11-30 |
| Rama | `feature/redesign-ux-ui` |
| HEAD base (último commit) | `65bd370a6b772ada40000391348da25730e51deb` |
| Commit/push | **No realizados** |
| `package:http` (pubspec.lock) | **1.5.0** |

---

## 1. Archivos modificados / nuevos

| Archivo | Rol |
|---|---|
| `lib/core/network/http_timeouts.dart` | **Nuevo** — matriz centralizada de timeouts |
| `lib/core/network/api_client.dart` | Timeout en GET/POST/DELETE (30 s) y refresh (15 s) |
| `lib/data/services/auth_service.dart` | Timeout login 20 s (+ higiene T5.2 preservada) |
| `lib/data/services/document_service.dart` | Timeout documentos 90 s; rethrow `AuthException` |
| `lib/core/auth/auth_failure.dart` | Código `TIMEOUT` + mensaje UI específico |
| `test/auth/api_client_timeout_test.dart` | **Nuevo** — batería T5.3 |
| `test/auth/auth_failure_test.dart` | Asserts de timeout tipado |
| `lib/data/services/vacaciones_permisos_service.dart` | Sin cambio de networking (solo T5.2 logs, preservado) |
| `lib/features/vacaciones/presentation/solicitar_vacaciones_screen.dart` | Idem T5.2 |

**No modificados:** ConnectionService, SessionCleanup/TokenStorage, MarcacionSecurityGuard, DeviceTokenStorage, AndroidManifest, Info.plist, dependencias.

---

## 2. Timeouts implementados y ubicación

| Operación | Valor | Dónde |
|---|---:|---|
| Login trabajador | 20 s | `AuthService._rawPost(..., timeout: HttpTimeouts.login)` |
| Refresh token | 15 s | `ApiClient._performRefresh` → `.timeout(HttpTimeouts.refresh)` |
| GET/POST/DELETE estándar | 30 s | `ApiClient._dispatch` default `HttpTimeouts.standard` |
| Marcaciones | 30 s | Mismo default vía `ApiClient` (sin override) |
| Documentos PDF/Base64 | 90 s | `DocumentService` → `ApiClient.get(..., timeout: HttpTimeouts.documents)` |
| ConnectionService | 20 s | **Sin cambio** |
| Logout / SessionCleanup | 3 s | **Sin cambio** |

Parámetro opcional `Duration? timeout` en `ApiClient.get/post/delete` para overrides por operación.

---

## 3. Manejo de `TimeoutException`

1. `Future.timeout` lanza `TimeoutException`.
2. `classifyTransportError` → `AuthException.network` con `code: TIMEOUT`.
3. `userFacingMessage` distingue timeout: *“La conexión está tardando demasiado…”* (no se confunde con credenciales inválidas).
4. **No** se llama a `TokenStorage.clear*` por timeout.
5. Refresh timeout: tokens conservados (igual que red/5xx en T2.4).
6. Login timeout: no escribe access/refresh.
7. DocumentService: rethrow `AuthException` sin inventar PDF parcial.

Login UI ya cierra el loader en `catch` y usa `userFacingMessage` (`login_screen.dart`).

---

## 4. Consideraciones de cancelación de solicitudes

- `package:http` **1.5.0** (lock) expone helpers `Abortable` en versiones recientes del paquete, pero las APIs usadas (`Client.get/post/delete`) **no** abortan el socket al aplicar solo `Future.timeout`.
- Esta implementación **garantiza** que la app deja de esperar y clasifica el error; **no afirma** cancelación del I/O HTTP subyacente.
- No se cierra el `http.Client` compartido de `ApiClient` ante timeout (rompería otras peticiones).
- No se añadieron dependencias ni se actualizó `http` sin aprobación.

---

## 5. Pruebas agregadas y resultados

Archivo: `test/auth/api_client_timeout_test.dart`

| Caso | Resultado |
|---|---|
| GET colgado → timeout | OK |
| POST colgado → timeout, tokens intactos | OK |
| DELETE colgado → timeout | OK |
| GET exitoso con timeout activo | OK |
| Refresh colgado → timeout, tokens intactos | OK |
| Un solo intento (sin retries extra) | OK |
| 401 + refresh OK (un reintento) | OK |
| Timeout A no altera tokens B | OK |
| Login timeout sin guardar tokens | OK |
| Documentos timeout tipado | OK |
| Matriz defaults 20/15/30/90 | OK |

Tests existentes de refresh 5xx, single-flight y A/B siguen en `api_client_session_test.dart` (verdes).

Timeouts en tests acelerados con `HttpTimeouts.debugUseShortTimeouts()` (≈40 ms).

---

## 6. Suite completa / analyze / build

| Comando | Resultado |
|---|---|
| `flutter test` | **513 passed** (502 previos + nuevas T5.3 / ajustes) |
| `flutter analyze` | Exit 0 — 132 issues previos (infos); sin errores nuevos de T5.3 |
| `git diff --check` | OK |
| `flutter build apk --debug` | OK → `build/app/outputs/flutter-apk/app-debug.apk` |
| `adb install -r` | **Success** (sin desinstalar / sin borrar datos) |
| UI emulador | Splash/Login Flutter tras `am start` |
| Logcat | Sin `FATAL EXCEPTION` / `FlutterError` relevantes en la muestra |
| iOS | **No probado** (sin macOS) |

---

## 7. T2.4 y T3.2

- Single-flight refresh, aislamiento A/B, un reintento post-401: **intactos**.
- TokenStorage / Secure Storage / Recordarme: **sin cambios de diseño**.
- SessionCleanup logout 3 s: **conservado**.

---

## 8. Riesgos pendientes

- I/O HTTP puede continuar en background tras timeout (limitación `package:http` + Client compartido).
- HTTP en APIs cliente / ATS iOS (T4) sin cambio.
- Reintento POST tras 401+refresh sigue existiendo (T5-H4); no se añadieron retries por timeout.
- Validación manual recomendada: login lento, descarga de boleta/PDF grande, marcación con red pobre.

---

## 9. Validación manual sugerida

1. Login con red normal → OK.
2. Forzar red muy lenta / airplane a mitad de login → mensaje de timeout, loader cerrado, campos conservados, sin tokens.
3. Abrir boletas/certificados → carga o error controlado ≤ ~90 s.
4. Usar app con sesión válida tras timeouts de red → sin logout espurio.
5. Confirmar Recordarme y tokens Secure Storage tras varios timeouts.

---

## 10. Confirmaciones

- [x] Sin contratos API cambiados
- [x] Sin HTTP→HTTPS ni T4
- [x] Sin retry automático por timeout/5xx
- [x] Sin nuevas dependencias
- [x] Sin commit ni push
- [x] Higiene de logs T5.2 preservada

**Fin T5.3 — pendiente revisión humana antes de cerrar / commit.**
