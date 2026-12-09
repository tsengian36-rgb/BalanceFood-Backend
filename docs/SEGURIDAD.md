# Checklist de seguridad (Tarea 3)

Revisión de los tres repositorios: API (`BalanceFood-Backend`), web (`BalanceFood-Frontend`) y app
móvil (`BalanceFood/mobile`). Cada punto incluye su evidencia: archivo, prueba automática o comando
reproducible.

| # | Punto | Estado |
|---|---|---|
| 1 | Sin secretos en el repositorio ni en el historial; `.env` fuera de Git y `.env.example` documentado | ✅ |
| 2 | Configuración por variables de entorno | ✅ |
| 3 | Validación de datos: strong parameters y validaciones de modelo | ✅ |
| 4 | Autenticación en la API, la web y la app móvil | ✅ |
| 5 | Autorización por rol y por propietario del recurso (Pundit) | ✅ |
| 6 | Endpoints protegidos: ninguno sensible responde sin token válido | ✅ |
| 7 | HTTPS en producción | ✅ |
| + | Análisis automático en CI: Brakeman, bundler-audit, npm audit | ✅ |

---

## 1. Sin secretos en el repositorio ni en el historial

### Revisión del historial completo

Se revisaron todos los commits de todas las ramas: 83 del backend, 41 de la web y 38 del repositorio
móvil y de documentación. La revisión buscó:

- **Archivos sensibles alguna vez versionados:** `.env`, `master.key`, `*.pem`, `*.key`,
  `*.keystore`, `*.jks`, `credentials.json`. Resultado: **ninguno**. Solo aparecen los
  `.env.example`, que no tienen valores reales.
- **Patrones de secretos en el contenido de cada commit:**
  - claves privadas;
  - claves de AWS (`AKIA…`);
  - tokens de GitHub (`ghp_…`, `github_pat_…`), de Slack y de Stripe;
  - claves de Google (`AIza…`);
  - JWT;
  - asignaciones de `secret_key_base`, `jwt_secret`, `api_key` o `password` con valores largos.

  Resultado: **0 coincidencias**.

El comando para repetir la revisión en cualquiera de los repositorios es:

```bash
git log --all --pretty=format: --name-only | sort -u \
  | grep -E '(^|/)\.env($|\.)|master\.key|\.pem$|\.key$|\.keystore$|\.jks$|credentials\.json'
git log --all -p | grep -E '^\+' | grep -E -i \
  'BEGIN (RSA |EC |OPENSSH |)PRIVATE KEY|AKIA[0-9A-Z]{16}|ghp_|github_pat_|xox[baprs]-|sk_live_|AIza|eyJ[A-Za-z0-9_-]{10,}\.eyJ'
```

### `.env` fuera de Git

| Repositorio | `.gitignore` | Ejemplo documentado |
|---|---|---|
| API | `.env*` con la excepción `!.env.example` | [`.env.example`](../.env.example): base de datos, `SECRET_KEY_BASE`, CORS y servidor |
| Web | `.env` | `.env.example`: `VITE_API_URL` |
| Móvil | `.env` | `mobile/.env.example`: `EXPO_PUBLIC_API_URL` |

- **Rails credentials:** no se usan. No hay `config/master.key` ni `credentials.yml.enc`; todo se
  configura por variables de entorno.
- **Usuarios de demostración:** sus contraseñas (`Password123`) son públicas a propósito y están
  documentadas. `db/seeds.rb` no se ejecuta en producción: el entrypoint usa `db:migrate`, no
  `db:prepare`.

## 2. Configuración por variables de entorno

| Variable | Dónde se usa |
|---|---|
| `DATABASE_URL`, `DB_HOST`, `DB_USERNAME`, `DB_PASSWORD` | `config/database.yml` |
| `SECRET_KEY_BASE` | Firma las cookies y **los JWT** (`app/services/json_web_token.rb` usa `secret_key_base`) |
| `FRONTEND_ORIGIN` | `config/initializers/cors.rb`: solo la web publicada puede llamar a la API desde un navegador |
| `RAILS_LOG_LEVEL`, `RAILS_MAX_THREADS`, `PORT`, `WEB_CONCURRENCY` | `config/environments/production.rb` y `config/puma.rb` |
| `VITE_API_URL` / `EXPO_PUBLIC_API_URL` | URL de la API en la web y en la app móvil |

En producción, Jenkins inyecta los secretos desde su almacén de credenciales (`Jenkinsfile`,
`withCredentials`):

- `secondfood-database-url`;
- `secondfood-secret-key-base`.

Los secretos no se escriben en ningún archivo del repositorio.

## 3. Validación de los datos que envía el usuario

**Strong parameters en todos los controladores que escriben:**

| Controlador | Atributos permitidos |
|---|---|
| `auth#signup` | `name`, `email`, `password`, `monthly_allowance` |
| `restaurants` | `name`, `category`, `address`, `description`, `campus_id`, `latitude`, `longitude`, y `owner_id` solo para el admin |
| `menu_items`, `expenses`, `campuses` | Su propio `permit(...)` |

- **El rol nunca se asigna en masa.** En el registro solo se aceptan `student` o `merchant`
  (`User::SELF_ASSIGNABLE_ROLES`); cualquier otro valor queda como estudiante. En
  `admin/users#update` el rol se asigna de forma explícita.
- **Los filtros de búsqueda también pasan por strong parameters**
  (`params.permit(*RestaurantsQuery::FILTERS)`).

**Validaciones de modelo, respaldadas por restricciones en la base de datos:**

| Modelo | Validaciones |
|---|---|
| `User` | Nombre obligatorio, correo único con formato válido, contraseña de 8+ caracteres (bcrypt, `has_secure_password`) y asignación mensual entera ≥ 0 |
| `MenuItem` | Precio entero entre 1 y 100.000; en la base, `CHECK price > 0` |
| `Restaurant` | Nombre único por campus, latitud y longitud en rango y siempre juntas, y el dueño debe tener rol comercio |

Los errores se devuelven con **422 y agrupados por campo** (`render_validation_errors`).

**Evidencia:** `spec/models/*`, `spec/requests/auth_flow_spec.rb` y
`spec/requests/authorization_spec.rb`.

## 4. Autenticación en la API, la web y la app móvil

**API:**

- **JWT HS256 que vence en 24 horas.** Cada token tiene un `jti`; al cerrar sesión, ese `jti` se
  guarda en `revoked_tokens` y el token deja de servir (`ApplicationController#authenticate_with_token`).
- **Contraseñas con bcrypt.**
- **Rate limiting con Rack::Attack:**

  | Límite | Valor |
  |---|---|
  | Login por correo | 5 por minuto |
  | Login por IP | 30 por minuto |
  | Registro por IP | 15 cada 5 minutos |
  | API completa por IP | 1.500 cada 5 minutos |

  Evidencia: `spec/requests/rate_limit_spec.rb`.

**Web:**

- El cliente HTTP único (`src/api/client.js`) agrega `Authorization: Bearer`.
- Ante cualquier 401 se cierra la sesión y se vuelve al login.
- Las rutas privadas tienen guardas por rol (`src/auth/guards.jsx`).

**Móvil:**

- El token se guarda cifrado en el dispositivo con **expo-secure-store**
  (`mobile/src/auth/tokenStorage.js`), no en texto plano.
- El cliente HTTP único (`mobile/src/api/client.js`) gestiona el 401 y cierra la sesión.

## 5. Autorización por rol y por propietario (Pundit)

Hay una política por recurso en `app/policies`:

- `RestaurantPolicy`;
- `MenuItemPolicy`;
- `ExpensePolicy`;
- `CampusPolicy`;
- `UserPolicy`.

| Rol | Puede |
|---|---|
| Estudiante | Ver el catálogo y gestionar **solo sus** gastos y su resumen |
| Comercio | Crear locales y editar o borrar **solo los suyos** y sus cartas |
| Administrador | Todo, incluidos campus y roles de usuarios |

- Un acceso no permitido responde **403** (`rescue_from Pundit::NotAuthorizedError`).
- Los listados se filtran con `policy_scope`, por ejemplo en "Mis locales" y "Mis gastos".
- **Evidencia:**
  - `spec/policies/*`, que es la matriz de permisos;
  - `spec/requests/authorization_spec.rb`: por ejemplo, un comercio no puede editar el local de
    otro y un estudiante no ve los gastos ajenos.

## 6. Endpoints protegidos

`ApplicationController` exige token en **todas** las acciones (`before_action :authenticate_request!`).
Las únicas excepciones son públicas por diseño:

| Endpoint público | Motivo |
|---|---|
| `POST /auth/signup`, `POST /auth/login` | Obtener la sesión |
| `GET /restaurants`, `GET /restaurants/:id` | El catálogo se puede explorar sin cuenta |
| `GET /campuses`, `GET /campuses/:id`, `GET /menu_items`, `GET /menu_items/:id` | Igual que el catálogo |
| `GET /up` | Chequeo de salud del despliegue |

Todo lo demás responde **401 sin token válido**, por ejemplo:

- gastos, resumen y recomendaciones;
- perfil;
- crear, editar o borrar locales, platos y campus;
- "Mis locales";
- administración de usuarios;
- `/auth/me` y `/auth/logout`.

**Evidencia automática:** `spec/requests/protected_endpoints_spec.rb` recorre los **23 endpoints
sensibles** en cuatro casos y exige **401 en todos**:

1. sin token;
2. con un token vencido;
3. con un token revocado (después del logout);
4. con un token firmado con otra clave.

Además:

- `spec/requests/auth_flow_spec.rb` prueba el ciclo registro → me → logout → token revocado;
- `spec/requests/authorization_spec.rb` prueba el 401 sin sesión y el 403 por rol o propietario.

Verificación manual con la misma imagen Docker de producción:

```bash
$ curl -s -o /dev/null -w "%{http_code}\n" http://localhost:3000/api/v1/expenses
401
```

## 7. HTTPS en producción

- `config/environments/production.rb` activa:
  - `config.force_ssl = true`: redirige HTTP a HTTPS y envía HSTS;
  - `config.assume_ssl = true`, para funcionar detrás del proxy inverso con TLS.

  Solo `/up` queda excluido de la redirección, para el chequeo de salud interno.
- **Dominios publicados:** `https://apisecondfood.frubilarz.cl` (API) y
  `https://websecondfood.frubilarz.cl` (web). La APK se compila contra la URL `https://`.

## Análisis automático en CI (cada push y Pull Request)

| Repositorio | Herramientas | Resultado |
|---|---|---|
| API | **Brakeman** `--exit-on-warn` y **bundler-audit** `--update` | 0 advertencias y 0 vulnerabilidades |
| Web | **npm audit** `--omit=dev --audit-level=high` | 0 vulnerabilidades en dependencias de producción |
| Móvil | **npm audit** `--omit=dev --audit-level=high` | Sin vulnerabilidades altas ni críticas |

En la móvil queda una vulnerabilidad moderada (`minimatch`) dentro del CLI de Expo, que se usa al
compilar y no forma parte de la app.

### Hallazgos corregidos durante la Tarea 3

| Hallazgo | Herramienta | Corrección |
|---|---|---|
| Rails 7.1 sin soporte (~30 avisos) | bundler-audit, Brakeman | Actualización a **Rails 8.1.4.1** |
| RCE crítico en Ruby 3.3.6 (CVE-2026-132825) | Brakeman | **Ruby 3.3.14** en Gemfile, Dockerfile, Jenkinsfile y CI |
| Asignación masiva de `role` | Brakeman | El rol se asigna de forma explícita |
| Open redirect y ReDoS en React Router 6 | npm audit | **React Router 7.18.7** |
| `cross-spawn` (alta) | npm audit (móvil) | `npm audit fix` |
