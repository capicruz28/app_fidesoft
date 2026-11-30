# T5.4-B1 — Implementación del clasificador HTTP

| Campo | Valor |
|---|---|
| Fase | T5.4-B1 |
| Fecha | 2026-11-30 |
| HEAD base | `b4d4b058e192266de0ab3ce61967babe8de8ca75` |
| Diseño | `docs/seguridad/T5_4_B0_DISENO_TECNICO.md` |
| Commit/push | **No** realizados |
| Siguiente | B2 (pendiente autorización) |

---

## 1. Archivos modificados

| Archivo | Cambio |
|---|---|
| `lib/core/auth/auth_failure.dart` | `RATE_LIMITED`, `retryAfter`, `parseRetryAfterHeader`, `classifyApiHttpStatus`, helper compartido 403/408/429/5xx; login/refresh reutilizan lo común |
| `test/auth/auth_failure_test.dart` | Cobertura B1 (Retry-After, API, login/refresh) |
| `docs/seguridad/T5_4_B1_IMPLEMENTACION_CLASIFICADOR.md` | Este informe |

**No modificados (restricción):** `api_client.dart`, servicios, pantallas, TokenStorage, SessionCleanup, ConnectionService, MarcacionSecurityGuard, DeviceTokenStorage, `pubspec.yaml`.

---

## 2. Diseño final del clasificador

### 2.1 Extensiones `AuthException`

- `rateLimitedCode = 'RATE_LIMITED'`
- `Duration? retryAfter`
- `bool isRateLimited`
- `factory AuthException.rateLimited` → `kind: application` + código (sin nuevo enum)
- `userFacingMessage`:
  - con `retryAfter.inSeconds > 0`: *Demasiadas solicitudes. Intente de nuevo en N segundos.*
  - sin espera útil: *Demasiadas solicitudes. Espere un momento e intente de nuevo.*

### 2.2 `parseRetryAfterHeader(raw, {nowUtc})`

| Entrada | Resultado |
|---|---|
| null / vacío | `null` |
| entero > 0 | `Duration(seconds: n)` |
| entero ≤ 0 | `null` |
| HTTP-date futuro (UTC) | delta hasta esa fecha |
| HTTP-date vencido | `null` |
| basura | `null` |

Sin valores por defecto inventados. Sin countdown/backoff/reintentos.

### 2.3 Flujo de clasificación

```
401 login     → INVALID_CREDENTIALS        (sin cambio)
401 refresh   → SESSION_EXPIRED            (ApiClient limpia solo si isSessionExpired)
401 API       → SESSION_EXPIRED            (classifyApiHttpStatus)
403 / 408 / 429 / 5xx → _classifySharedHttpStatus
400 / 409 / 422 / otros 4xx → application + detail
```

`classifyLoginHttpStatus` y `classifyRefreshHttpStatus` conservan su rama 401 y delegan el resto compartido. Parámetros opcionales `headers` / `nowUtc` no rompen callers existentes.

**ApiClient intacto:** solo borra tokens cuando `failure.isSessionExpired`; por tanto refresh 429/5xx **no** borran tokens.

---

## 3. Pruebas y validación

| Comando | Resultado |
|---|---|
| `flutter test test/auth/auth_failure_test.dart` | **24** passed |
| `flutter test` | **532** passed |
| `flutter analyze` (proyecto) | Exit 1 — **132 infos** preexistentes (`deprecated_member_use` material); **0** hallazgos en `auth_failure.dart` / su test |
| `flutter analyze lib/core/auth/auth_failure.dart test/auth/auth_failure_test.dart` | Sin issues en archivos B1 |
| `git diff --check` | Limpio |
| `flutter build apk --debug` | OK → `build/app/outputs/flutter-apk/app-debug.apk` |
| `adb install -r` | Success (`com.fidesoft.app`) |
| Arranque | `MainActivity` resumed, pid activo |

### Casos B1 cubiertos

- 429 sin / con segundos / HTTP-date futuro / vencido / inválido
- 403 no sesión; 408 timeout; 500 server; 400/409/422 detail
- Login 401 = `INVALID_CREDENTIALS`; Refresh 401 = `SESSION_EXPIRED`
- Refresh 429 y 5xx: `isSessionExpired == false` (no limpieza)

---

## 4. Compatibilidad T2.4 / T3.2 / T5.3

| Área | Estado |
|---|---|
| T2.4 single-flight / A/B / retry 401 | Sin cambios en `ApiClient`; suites session/timeout verdes |
| T2.4 refresh 5xx/timeout conservan tokens | Sin cambio; 429 tipado tampoco es `sessionExpired` |
| T3.2 Recordarme / TokenStorage | No tocados; tests remember-me / session_cleanup en suite completa OK |
| T5.3 timeouts / `TIMEOUT` | Intactos; 408 ahora también tipa `TIMEOUT` vía clasificador compartido |

---

## 5. Riesgos / desviaciones

| ID | Nota |
|---|---|
| D1 | `RATE_LIMITED` usa `kind: application` (diseño B0) — sin nuevo `AuthFailureKind` |
| D2 | Login/refresh aceptan `headers` opcionales; **aún no** se pasan desde `AuthService`/`ApiClient` (B2+). Un 429 de refresh **hoy** tipa `RATE_LIMITED` pero `retryAfter` será null hasta que el caller reenvíe headers |
| D3 | Servicios de negocio aún no llaman `classifyApiHttpStatus` (alcance B2) |
| D4 | `adb` no está en PATH del shell; se usó ruta absoluta del SDK |

---

## Confirmaciones

- Solo B1 implementado.
- Sin commit ni push.
- **No se inicia B2** hasta nueva autorización.

**Fin T5.4-B1.**
