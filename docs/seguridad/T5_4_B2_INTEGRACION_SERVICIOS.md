# T5.4-B2 — Integración del clasificador HTTP en servicios

| Campo | Valor |
|---|---|
| Fase | T5.4-B2 |
| Fecha | 2026-11-30 |
| HEAD base | `b4d4b058e192266de0ab3ce61967babe8de8ca75` (+ cambios B1 locales sin commit) |
| Diseño | `docs/seguridad/T5_4_B0_DISENO_TECNICO.md` |
| Predecesor | `docs/seguridad/T5_4_B1_IMPLEMENTACION_CLASIFICADOR.md` |
| Commit/push | **No** realizados |
| Siguiente | B3 (pendiente autorización) |

---

## 1. Archivos modificados

| Archivo | Cambio |
|---|---|
| `lib/core/network/api_client.dart` | Pasa `response.headers` a `classifyRefreshHttpStatus` |
| `lib/data/services/auth_service.dart` | Pasa `response.headers` a `classifyLoginHttpStatus` |
| `lib/data/services/avisos_service.dart` | `classifyApiHttpStatus` + rethrow `AuthException` |
| `lib/data/services/marcaciones_service.dart` | Idem |
| `lib/data/services/vacaciones_permisos_service.dart` | Idem; solapes 400 intactos; tipado en aprobar/rechazar/listados |
| `lib/data/services/document_service.dart` | Solo 401 → `AuthException.sessionExpired` (catch ya preservaba tipado) |
| `test/auth/api_client_session_test.dart` | Refresh 429 + Retry-After conserva tokens |
| `test/avisos/avisos_service_error_test.dart` | **Nuevo** |
| `test/marcaciones/marcaciones_service_error_test.dart` | **Nuevo** |
| `test/vacaciones/vacaciones_service_error_test.dart` | **Nuevo** |
| `docs/seguridad/T5_4_B2_INTEGRACION_SERVICIOS.md` | Este informe |

**No modificados:** TokenStorage, SessionCleanup, ConnectionService, MarcacionSecurityGuard, DeviceTokenStorage, pantallas B3, `pubspec.yaml`, contratos API.

---

## 2. Clasificaciones integradas

| Status | Login | Refresh (ApiClient) | Servicios negocio |
|---|---|---|---|
| 401 | `INVALID_CREDENTIALS` | `SESSION_EXPIRED` + limpia tokens | `sessionExpired` tipado |
| 403 | permission | permission, **no** limpia | permission |
| 408 | TIMEOUT | TIMEOUT | TIMEOUT |
| 429 | `RATE_LIMITED` + headers | `RATE_LIMITED` + headers, **no** limpia | `RATE_LIMITED` + headers |
| 5xx | server | server, **no** limpia | server |
| 400/409/422 | application + detail | application + detail | application + detail (solape vacaciones sigue siendo `Exception('SOLICITUD_FECHAS_SOLAPADAS')`) |

Single-flight, A/B y reintento único 401: **sin cambios de lógica** (solo propagación de headers en la rama de fallo de refresh).

---

## 3. Manejo de `Retry-After`

- Refresh: headers de la respuesta 429 llegan a `classifyRefreshHttpStatus` → `AuthException.retryAfter`.
- Login: headers llegan a `classifyLoginHttpStatus`.
- Servicios: `response.headers` en `classifyApiHttpStatus`.
- Ausente/inválido → `retryAfter == null` (sin inventar).

---

## 4. Errores tipados preservados

Patrón unificado en Avisos / Marcaciones / Vacaciones:

```dart
} on AuthException {
  rethrow;
} catch (e) {
  if (isSessionExpiredError(e)) rethrow;
  // envoltorio residual solo para no tipados
}
```

Migración `Exception('SESSION_EXPIRED')` → `AuthException.sessionExpired(statusCode: 401)` únicamente en ramas HTTP 401 (incl. DocumentService).

---

## 5. Pruebas y validación

| Comando | Resultado |
|---|---|
| Tests B2 específicos (avisos/marcaciones/vacaciones + session + auth_failure) | **56** passed |
| `flutter test` | **551** passed |
| `flutter analyze` (archivos B2) | 2 avisos preexistentes/estilo (`unnecessary_non_null_assertion` auth_service, `prefer_null_aware_operators` vacaciones); **0 errores nuevos** |
| `flutter analyze` (proyecto) | **132** infos preexistentes (material deprecated); sin incremento atribuible a B2 |
| `git diff --check` | Limpio (sin whitespace error) |
| `flutter build apk --debug` | OK |
| `adb install -r` | Success |
| Arranque | `com.fidesoft.app/.MainActivity` resumed, pid activo |

---

## 6. Compatibilidad T2.4 / T3.2 / T5.3

| Área | Estado |
|---|---|
| T2.4 single-flight / A/B / retry 401 | Suites session verdes; sin cambio estructural |
| Refresh 5xx / 429 / timeout | Tokens conservados (probado 503 + 429 nuevo) |
| T3.2 Recordarme / storage | No tocados |
| T5.3 timeouts | Timeout tipado llega intacto a callers de servicio |

---

## 7. Riesgos / limitaciones pendientes (B3+)

| ID | Nota |
|---|---|
| L1 | DocumentService: 404/500 de negocio siguen ramas especiales; 429 en else aún no usa clasificador en todos los métodos (401 sí tipado) |
| L2 | Conteos pendientes vacaciones siguen tragando errores → `0` (comportamiento previo) |
| L3 | FCM `registrarTokenDispositivo` sigue best-effort |
| L4 | UX POST incierto / diálogos → **B3** |
| L5 | Pantallas pueden seguir mostrando `toString()` genérico hasta B3 |

---

## Confirmaciones

- Solo B2 implementado (más B1 aún uncommitted en el working tree).
- Sin commit ni push.
- **No se inicia B3** hasta autorización.

**Fin T5.4-B2.**
