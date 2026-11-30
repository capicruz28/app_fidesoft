# T5.3-R — Revisión de seguridad: solicitudes después de timeout

| Campo | Valor |
|---|---|
| Fase | T5.3-R (solo lectura) |
| Fecha | 2026-11-30 |
| Código revisado | Implementación T5.3 en working tree |
| `package:http` (pubspec.lock) | **1.5.0** |
| Commit/push | No realizados; **ningún archivo de producción modificado** en esta revisión |

---

## 1. Resumen ejecutivo

`Future.timeout()` en T5.3 **corta la espera del aislado Dart**, no el transporte HTTP ni el procesamiento en el servidor.

| Pregunta | Respuesta corta |
|---|---|
| ¿La solicitud HTTP sigue después del timeout? | **Sí (en la práctica actual).** El Future subyacente de `Client.get/post/delete` no se cancela. |
| ¿Una respuesta tardía puede cambiar la autenticación? | **No en el camino de código actual** de login/refresh: las escrituras a `TokenStorage` están *después* del `await` que ya lanzó timeout; el resultado tardío se descarta. |
| ¿Un POST puede completarse en el servidor tras timeout en Flutter? | **Sí.** Si el request ya salió (o el servidor ya lo aceptó), el timeout del cliente no lo revierte. |
| ¿El usuario puede duplicar operaciones? | **Sí, riesgo real** en POST de negocio (marcación, vacaciones/permisos, avisos) si reintenta tras ver timeout. |
| ¿`Abortable` sin cerrar el Client compartido? | **Sí es posible** en 1.5.0 vía `AbortableRequest` + `Client.send`; aborta la *request* IO, no el `Client` estático. |
| ¿Cancelar una solicitud sin afectar concurrentes? | **Sí a nivel de transporte** con abort por request; **no** cancela trabajo ya hecho en el servidor. |

**Conclusión:** T5.3 mitiga hang de UI y evita escribir tokens en el path de timeout; **no** elimina efectos de lado en el backend ni duplicados por reintento manual.

---

## 2. Modelo mental: cuatro conceptos distintos

```text
[Usuario / UI]
     │  Timeout de espera  ←── Future.timeout (T5.3)  ✅ implementado
     ▼
[Future Dart / ApiClient]
     │  Cancelación del transporte  ←── Abortable + IoClient.abort  ❌ no usado hoy
     ▼
[Red / socket]
     │
     ▼
[Servidor]  Operación ya recibida o procesada  ←── independiente del cliente
     │
     ▼
[Respuesta tardía]  Completa el Future original; si ya hubo timeout, nadie la consume
```

| Concepto | Qué significa | Estado en Fidesoft T5.3 |
|---|---|---|
| **Timeout de espera** | La app deja de esperar el Future | Implementado (`_dispatch`, login, refresh) |
| **Cancelación del transporte** | Abortar la request HTTP en el `HttpClient` | No implementado (solo `get/post/delete` + `.timeout`) |
| **Operación ya en servidor** | El backend recibió/procesó el body | Posible tras timeout; no reversible desde Flutter |
| **Respuesta tardía** | Headers/body llegan después del timeout | Future original puede completar; resultado ignorado por el `await` que ya falló |

---

## 3. Evidencia en código T5.3

### 3.1 `ApiClient._dispatch`

```152:174:lib/core/network/api_client.dart
  /// Limitación: `Future.timeout` no cancela el I/O subyacente del Client
  /// compartido; solo deja de esperar en el aislado Dart.
  static Future<http.Response> _dispatch(...) {
    ...
    return future.timeout(timeout);
  }
```

- Se crea `future = _client.get|post|delete(...)`.
- Se retorna `future.timeout(timeout)`.
- **Comprobado:** no hay `AbortableRequest`, no hay `abortTrigger`, no se llama `Client.close()`.

### 3.2 Refresh

```247:258:lib/core/network/api_client.dart
      response = await _client
          .post(...)
          .timeout(HttpTimeouts.refresh);
    } catch (e) {
      // Conectividad/TLS/timeout: conservar tokens.
      throw classifyTransportError(e);
    }
```

Las escrituras `TokenStorage.setAccessToken/setRefreshToken` solo ocurren **después** de un `await` exitoso (status 200 y validaciones). Si vence el timeout, se lanza antes de escribir.

**Respuesta tardía de refresh:** el Future del `post` puede completar luego con 200; como nadie espera ya ese Future (el `.timeout` ya completó con error), **ese 200 no ejecuta** el bloque que persiste tokens.
**Comprobado (estructura de control):** no hay listener/`then` adicional que escriba tokens al completar el Future original.

**Matiz:** el refresh HTTP puede haber rotado tokens **en el servidor** aunque el cliente conserve los viejos tras timeout. Eso es un riesgo de sesión desalineada (cliente con refresh antiguo vs servidor que ya emitió uno nuevo), no de “escritura fantasma” en Secure Storage por la respuesta tardía.

### 3.3 Login (`AuthService`)

```66:99:lib/data/services/auth_service.dart
  // _rawPost → future.timeout(HttpTimeouts.login)
  final response = await _rawPost(..., timeout: HttpTimeouts.login);
  if (response.statusCode == 200) {
    await TokenStorage.setAccessToken(...);
```

Misma lógica: timeout → no se alcanza el bloque 200 → **no se guardan tokens por el path del caller**.

**Respuesta tardía de login 200:** descartada; no hay segundo `then` que persista.
**Riesgo servidor:** el login pudo crear sesión/refresh en el tenant; el usuario ve error de timeout y puede volver a intentar (nueva sesión o invalidación según política del backend — **desconocido sin código API**).

### 3.4 Documentos

GET con `timeout: HttpTimeouts.documents`. Timeout → `AuthException` rethrow; no se parsea Base64.
Respuesta tardía con PDF: ignorada por el caller; posible descarga/CPU en el aislado al completar el Future original (efecto menor de recursos, no de “documento válido” en UI).

### 3.5 Tests T5.3

`test/auth/api_client_timeout_test.dart` valida:

- Timeout tipado y tokens **no borrados**.
- Login timeout **no guarda** tokens.
- Un solo intento cliente (sin retries por timeout).
- A/B: timeout no limpia tokens de otra sesión.

**No prueban** (limitación de la batería actual):

- Que el Future HTTP subyacente siga vivo tras timeout.
- Que el servidor haya procesado un POST.
- Abortable / cancelación de transporte.
- Respuesta tardía que intente mutar estado (haría falta un test de carrera instrumentado).

---

## 4. Respuestas obligatorias (detalle)

### 4.1 ¿La solicitud HTTP subyacente continúa después del timeout?

**Sí.** Con el patrón actual (`Client.get/post/delete` + `Future.timeout`), la documentación del propio T5.3 y el comportamiento de Dart implican que el Future original sigue hasta completar o fallar. IO no se aborta.

### 4.2 ¿Puede una respuesta tardía modificar el estado de autenticación?

| Capa | ¿Puede mutar TokenStorage por respuesta tardía? |
|---|---|
| Login / refresh en código Flutter actual | **No** — persistencia solo tras `await` exitoso |
| Servidor (rotación de refresh, nueva sesión) | **Sí, potencial** — independiente del cliente |
| Otro código con `.then` sobre el Future original | **No existe** en ApiClient/AuthService revisados |

### 4.3 ¿Puede un POST terminar en el servidor después del timeout en Flutter?

**Sí.** Timeout de espera ≠ undo en backend. Especialmente si el body ya se envió o el servidor ya comenzó a procesar.

### 4.4 ¿Puede el usuario repetir y generar duplicados?

**Sí, riesgo comprobado a nivel de diseño de flujo** (no hace falta explotarlo):

1. UI muestra timeout / error de red.
2. Loader se libera (`LoginScreen` / pantallas con `finally` / banners).
3. Usuario pulsa de nuevo → segundo POST.

Aplicable a: **marcación**, **solicitar vacaciones/permisos**, aceptar avisos, aprobar, registro FCM (menor impacto), etc.

GET (documentos, listados): reintento suele ser idempotente en lectura; coste de carga, no de doble efecto de negocio (salvo side-effects raros en GET — no evidenciados aquí).

### 4.5 Posibilidades reales de cancelación en `package:http` 1.5.0

Comprobado en el paquete instalado (`http-1.5.0`):

| Mecanismo | Efecto |
|---|---|
| `Future.timeout` | Solo espera Dart |
| `Abortable` / `AbortableRequest` + `abortTrigger` | Abort por request si el Client lo soporta |
| `IOClient` | `HttpClientRequest.abort(...)` **antes** de tener respuesta completa; tras headers, inyecta error en el stream de respuesta |
| `Client.close()` | Cierra el cliente entero → **afecta concurrentes**; no es la herramienta correcta |
| `http.get` top-level (login fallback) | Cliente efímero interno; timeout igual no aborta sin Abortable |

Comentario del propio `io_client.dart`: el abort del SDK es efectivo hasta cierto punto del ciclo; **después de respuesta completa, abort no tiene efecto**.

### 4.6 ¿Usar `Abortable` sin cerrar el Client compartido?

**Sí.** Patrón viable (no implementado hoy):

1. Mantener `ApiClient._client` estático.
2. Construir `AbortableRequest('GET'|'POST'|..., uri, abortTrigger: delayedOrCompleter)`.
3. `await Response.fromStream(await _client.send(request))` con el mismo timeout/abortTrigger.
4. Completar `abortTrigger` al vencer el tiempo → `IOClient` aborta **esa** `ioRequest`.

No requiere `Client.close()`.

### 4.7 ¿Cancelar una solicitud individual sin afectar concurrentes?

**A nivel transporte (con Abortable):** sí — abort es por `HttpClientRequest`.
**A nivel servidor:** no — si ya procesó, el abort solo corta la lectura de respuesta / envío restante.
**Limitación IOClient:** si el request stream ya se cerró y hay respuesta, el abort no “borra” el trabajo del servidor; como mucho deja de consumir el body.

### 4.8 Limitaciones incluso con cancelación

1. No deshace transacciones en FastAPI.
2. Ventana de carrera: abort vs request ya en vuelo.
3. Login/refresh pueden haber mutado estado de sesión en servidor.
4. Respuestas ya bufferizadas pueden haberse leído parcialmente.
5. Tests actuales no cubren abort ni “POST fantasma”.
6. Idempotencia debe resolverse en **contrato backend** (keys, dedup), no solo en el cliente.

---

## 5. Evaluación por tipo de operación

### GET (listados, `/auth/me/`, estado marcación)

| Aspecto | Evaluación |
|---|---|
| Timeout de espera | 30 s (estándar) / 90 s documentos |
| Cancelación transporte hoy | No |
| Efecto servidor tras timeout | Lectura; generalmente sin mutación |
| Respuesta tardía en cliente | Ignorada por caller; sin persistencia de documento si ya hubo timeout |
| Reintento usuario | Seguro en la mayoría de casos |
| **Recomendación** | Timeout actual **aceptable**. Abortable opcional (ahorro de batería/red). Prioridad baja. |

### POST genérico vía ApiClient (incl. FCM register)

| Aspecto | Evaluación |
|---|---|
| Timeout espera | 30 s |
| Servidor tras timeout | **Puede haber aplicado el efecto** |
| Duplicados | **Alto** si UI permite reintento inmediato |
| Auth local | No escribe tokens (salvo endpoints que no lo hacen) |
| **Recomendación** | No añadir retry automático (ya prohibido). Valorar: deshabilitar botón hasta confirmación, mensaje “puede haberse registrado; verifique antes de reintentar”, idempotency-key con backend. Abortable reduce tráfico residual, **no** el riesgo de doble POST si el primero ya llegó. |

### Login (`AuthService._rawPost` + 20 s)

| Aspecto | Evaluación |
|---|---|
| Tokens locales tras timeout | **No se escriben** (comprobado en flujo) |
| Sesión servidor tardía | Posible |
| Reintento | Segundo login; depende de política de refresh/sesiones múltiples del API |
| Confusión UX | Mensaje TIMEOUT ≠ credenciales inválidas (T5.3) |
| **Recomendación** | Mantener no-escritura local. Documentar con backend: ¿login timeout deja refresh válido huérfano? Abortable opcional. No tratar respuesta tardía en background para auto-login silencioso (evitar sorpresas). |

### Refresh (15 s)

| Aspecto | Evaluación |
|---|---|
| Tokens locales tras timeout | Conservados (catch de transporte) |
| Servidor | Puede haber rotado refresh |
| Respuesta tardía en cliente | No persiste (await ya falló) |
| Riesgo | Cliente con refresh **viejo** si servidor invalidó el anterior al emitir uno nuevo |
| Single-flight | Completer falla; callers reciben error de red; no limpia sesión |
| **Recomendación** | Coordinar con backend rotación (reuse del mismo refresh hasta ack, o gracia). Abortable + no asumir undo. Reintento manual de la operación original (nuevo 401→refresh) es el camino natural. |

### Marcación (`MarcacionesService.marcar` → `ApiClient.post`)

| Aspecto | Evaluación |
|---|---|
| Timeout | 30 s estándar |
| Efecto servidor | **Crítico de negocio** si se registra y el usuario reintenta |
| UI | Loaders/bloqueos dependen de pantalla; reintento humano plausible |
| **Recomendación** | **Prioridad alta de producto/backend:** idempotencia (token de intento, dedup por dispositivo+timestamp+tipo) o consulta de estado antes de re-marcar. Abortable no basta. Timeout actual OK para UX. |

### Solicitud de vacaciones / permisos (`solicitarVacaciones` / `solicitarPermiso`)

| Aspecto | Evaluación |
|---|---|
| Timeout | 30 s |
| Duplicados | **Alto** (dos solicitudes) |
| **Recomendación** | Igual que marcación: idempotency o aviso UX + listado “mis solicitudes” antes de reenviar. Ya existe detección de solapes en algunos errores (`SOLICITUD_FECHAS_SOLAPADAS`) — útil como red de seguridad parcial, no como diseño de timeout. |

### Documentos PDF/Base64 (GET 90 s)

| Aspecto | Evaluación |
|---|---|
| Mutación auth | No |
| Documento parcial en UI | No si timeout antes del parse |
| **Recomendación** | Timeout actual adecuado. Abortable opcional para cortar descarga grande. |

---

## 6. Riesgos clasificados

| ID | Criticidad | Tipo | Descripción |
|---|---|---|---|
| R1 | **Alto** | Comprobado (flujo) | POST de negocio puede aplicarse en servidor tras timeout; reintento manual → duplicados (marcación, vacaciones). |
| R2 | **Medio** | Potencial | Refresh timeout tras rotación en servidor deja cliente con refresh obsoleto hasta próximo 401/fallo. |
| R3 | **Medio** | Comprobado (arquitectura) | Sin Abortable, conexiones/buffers pueden seguir activos tras timeout (batería/red). |
| R4 | **Bajo** | Comprobado (código) | Respuesta tardía de login/refresh **no** escribe TokenStorage en el path actual. |
| R5 | **Bajo** | Residual | Future original que falla tras timeout puede generar errores asíncronos no observados (generalmente ignorados por `.timeout`). |

---

## 7. Limitaciones que permanecen incluso con cancelación

1. Cancelar transporte ≠ rollback de FastAPI.
2. Si el request ya se envió, el servidor puede haber respondido 200 sin que el cliente lo vea.
3. Abort tardío (respuesta ya completa) no tiene efecto (`abortable.dart` / `io_client.dart`).
4. Idempotencia y UX de “¿seguro que no se registró?” siguen siendo necesarias.
5. Tests actuales no demuestran ni refutan procesamiento servidor.

---

## 8. Recomendación concreta (sin implementar en T5.3-R)

| Operación | Acción recomendada (futuro) |
|---|---|
| GET / documentos | Mantener timeout; Abortable opcional |
| Login | Mantener no-persistencia en timeout; alinear con backend sesiones huérfanas |
| Refresh | Mantener no-borrado local; revisar política de rotación con backend |
| Marcación / vacaciones / permisos POST | **Priorizar idempotencia o confirmación de estado**; mensaje UX anti-doble-envío; Abortable solo como complemento |
| ApiClient | Si se adopta Abortable: por request, **sin** `Client.close()`, preservar single-flight T2.4 |
| Tests | Añadir en fase posterior: carrera respuesta-tras-timeout no escribe tokens; (contrato) POST idempotente |

**No asumir** que cancelar el Future (hoy) o abortar el socket (mañana) cancela la operación en el servidor.

---

## 9. Confirmaciones de esta revisión

- Solo lectura; no se modificó código, tests ni dependencias.
- No se cambiaron contratos API ni se introdujeron reintentos.
- No commit / no push.

**Fin T5.3-R.**
