# BalanceFood — API (backend)

API REST de **BalanceFood**: estudiantes con la Beca de Alimentación JUNAEB comparan precios reales de los locales
de su campus, registran lo que comen y saben cuánto pueden gastar cada día para que el saldo alcance hasta fin de mes.
Es el único backend del producto: lo consumen la [web React](https://github.com/tsengian36-rgb/BalanceFood-Frontend)
y la [app móvil React Native](https://github.com/tsengian36-rgb/BalanceFood/tree/main/mobile).

Proyecto de **Computación Web y Móvil (INFO8)** — UTEM. Índice del proyecto: [BalanceFood](https://github.com/tsengian36-rgb/BalanceFood).

## Stack

Ruby 3.3.14 · Rails 8.1 (modo API) · PostgreSQL 14+ (16 en producción) · JWT (HS256) + bcrypt · **Pundit**
(autorización) · Rack::Attack (rate limiting) · RSpec + FactoryBot · rswag (Swagger/OpenAPI) · RuboCop ·
Brakeman · bundler-audit · GitHub Actions · Docker + Jenkins.

## Documentación de la Tarea 3

| | |
|---|---|
| [docs/MEJORA_ARQUITECTONICA.md](docs/MEJORA_ARQUITECTONICA.md) | Query object `RestaurantsQuery`: problema, situación inicial, solución con PR y beneficios |
| [docs/PERFORMANCE.md](docs/PERFORMANCE.md) | Optimización del catálogo medida con Postman (30 iteraciones): −87 % en `GET /restaurants` |
| [docs/postman/](docs/postman) | Colección, entornos, resultados de ambas ejecuciones y capturas |
| [docs/SEGURIDAD.md](docs/SEGURIDAD.md) | Checklist de seguridad con evidencia |

## Arquitectura

```
Cliente (web / móvil) ──HTTP JSON + Bearer JWT──► Rack::Attack ─► Rack::Cors ─► Rails router (/api/v1)
                                                                           │
                       ApplicationController: autenticación JWT (401) + Pundit (403) + rescue_from (404/400)
                                                                           │
                 Controladores delgados ─► Query objects (catálogo) ─┐
                                        ├► Servicios (recomendador, resumen) ┴► Modelos (validaciones, scopes) ─► PostgreSQL
                                        └► Serializadores (JSON explícito, sin password_digest, con permisos)
```

| Carpeta | Responsabilidad |
|---|---|
| `app/controllers/api/v1` | Endpoints REST; solo orquestan (strong params, `authorize`, render) |
| `app/policies` | Reglas de autorización por rol y por propiedad (Pundit) |
| `app/queries` | `RestaurantsQuery`: filtros, orden y precarga del catálogo (ver [mejora arquitectónica](docs/MEJORA_ARQUITECTONICA.md)) |
| `app/services` | `BudgetRecommendationService`, `MonthlySummaryService`, `BusinessCalendar`, `JsonWebToken` |
| `app/serializers` | Qué campos se exponen y los `permissions` que usan las interfaces |
| `spec/` | Modelos, servicios, políticas, request specs y specs Swagger |

## Puesta en marcha

Requisitos: Ruby 3.3.14, Bundler y PostgreSQL 14 o superior.

```bash
bundle install
bin/rails db:create db:migrate db:seed
bin/rails s                 # http://localhost:3000  (usa -b 0.0.0.0 para la app móvil en la red local)
```

Swagger UI: http://localhost:3000/api-docs

### Variables de entorno

| Variable | Uso |
|---|---|
| `DB_HOST`, `DB_USERNAME`, `DB_PASSWORD` | PostgreSQL en desarrollo y test (por defecto `localhost`, `postgres`, `postgres`) |
| `DATABASE_URL` | Conexión a PostgreSQL en producción |
| `SECRET_KEY_BASE` | Clave con que se firman los JWT en producción (`bin/rails secret`). Nunca en el repositorio |
| `FRONTEND_ORIGIN` | Orígenes permitidos por CORS, separados por coma (por defecto `http://localhost:5173`) |
| `RAILS_ENV` | `production` en el despliegue |

Todas están documentadas en [`.env.example`](.env.example) (`cp .env.example .env`; `.env` no se versiona).

## Usuarios de prueba (uno por rol)

Creados por `bin/rails db:seed` (idempotente). Contraseña de todos: **`Password123`**.

| Rol | Correo |
|---|---|
| Estudiante | `estudiante@balancefood.cl` |
| Comercio | `comercio@balancefood.cl` (dueño de *Casino Don Lucho* y *Cafetería Dieciocho*) |
| Comercio | `comercio2@balancefood.cl` (sin locales: útil para ver el 403) |
| Administrador | `admin@balancefood.cl` |

## Autenticación

1. `POST /auth/signup` y `POST /auth/login` devuelven un **JWT HS256** con `user_id`, `jti` y `exp` (24 h), más el usuario serializado. Contraseñas con bcrypt (`has_secure_password`).
2. Cada request protegida envía `Authorization: Bearer <token>`. `ApplicationController#authenticate_request!` verifica firma, vencimiento y que el `jti` no esté revocado; si falla responde **401**.
3. `DELETE /auth/logout` guarda el `jti` en `revoked_tokens`: ese token deja de servir aunque no haya expirado.
4. Los endpoints públicos (catálogo) aceptan token opcional: si viene, se usa para calcular `permissions`; si está vencido, se atiende como visitante.
5. Login y registro tienen rate limiting (Rack::Attack): 5 intentos por minuto por correo → **429**.

## Roles y autorización

Rol persistido en `users.role` (enum entero creado por migración, con `CHECK`): `student`, `merchant`, `admin`.
Al registrarse se elige estudiante o comercio; **admin solo lo asigna otro administrador**.
La autorización usa **Pundit** (`app/policies`). `Pundit::NotAuthorizedError` → **403** `{ "error": "No tienes permisos…", "code": "forbidden" }`.

| Acción | Administrador | Comercio | Estudiante | Sin sesión |
|---|---|---|---|---|
| Ver campus, locales y platos | Sí | Sí | Sí | Sí |
| Crear/editar/eliminar campus | Sí | 403 | 403 | 401 |
| Crear local | Sí | Sí (queda como dueño) | 403 | 401 |
| Editar/eliminar local y su carta | Todos | **Solo los propios** | 403 | 401 |
| CRUD de gastos | Solo los propios | Solo los propios | Solo los propios | 401 |
| Ver un gasto ajeno | Sí (soporte) | 403 | 403 | 401 |
| Listar usuarios / cambiar rol | Sí (no el propio) | 403 | 403 | 401 |

Cada local y plato serializado incluye `permissions` (`update`, `destroy`, `manage_menu`) calculados con la misma política,
para que web y móvil muestren u oculten acciones sin duplicar reglas.

## Endpoints (`/api/v1`)

| Módulo | Endpoints |
|---|---|
| Auth | `POST /auth/signup` · `POST /auth/login` · `DELETE /auth/logout` · `GET /auth/me` · `GET/PATCH /profile` |
| Campus | `GET /campuses` · `GET /campuses/:id` · `POST` · `PATCH` · `DELETE` (admin; 422 si tiene locales) |
| Locales | `GET /restaurants` (`campus_id`, `category`, `q`, **`lat`+`lng`** → orden por distancia y `distance_km`) · `GET /restaurants/mine` · `GET /restaurants/:id` (con carta) · `POST` · `PATCH` · `DELETE` |
| Platos | `GET /menu_items` (`restaurant_id`, `campus_id`, `category`, `min_price`, `max_price`, `q`, `available`) · `GET/POST/PATCH/DELETE` |
| Gastos | `GET /expenses?month=YYYY-MM` · `GET/POST/PATCH/DELETE /expenses/:id` (con `menu_item_id` el monto se toma del plato) |
| Presupuesto | `GET /summary` (saldo, presupuesto diario, proyección, alerta, gasto por categoría y últimos 7 días) · `GET /recommendations?budget=&campus_id=` |
| Administración | `GET /admin/users?role=` · `PATCH /admin/users/:id` |

Códigos: 200, 201, 204, 400, 401, 403, 404, 422 y 429. Errores con forma uniforme:
`{ "error": "Revisa los datos ingresados", "code": "invalid", "details": { "price": ["debe ser mayor que 0"] } }` (mensajes en español).

### Lógica de negocio

- **Saldo** = monto mensual de la beca − gastos del mes calendario.
- **Presupuesto diario** = saldo ÷ días hábiles (lunes a viernes) restantes del mes. Estado: `critico` (< $3.000), `medio` (< $5.000), `holgado`.
- **Proyección**: promedio gastado por día hábil transcurrido × días hábiles que quedan. Si el saldo proyectado se vuelve negativo se informa la fecha aproximada en que se agotaría (`runs_out_on`) y una alerta.
- **Cercanía**: fórmula de Haversine en SQL (`Restaurant.nearest_to`).

## Modelo de datos

| Tabla | Campos | Restricciones |
|---|---|---|
| `users` | name, email, password_digest, **role**, **monthly_allowance** | email único; role ∈ {0,1,2}; monthly_allowance ≥ 0 |
| `campuses` | name, address, latitude, longitude | name único; coordenadas en rango |
| `restaurants` | **campus_id** (FK), **owner_id** (FK users, nullify), name, category, address, description, latitude, longitude | (campus_id, name) único; coordenadas en rango |
| `menu_items` | restaurant_id (FK), name, description, price, category, available | price > 0; (restaurant_id, name) único |
| `expenses` | user_id (FK), menu_item_id (FK opcional), description, amount, spent_on | amount > 0; índice (user_id, spent_on) |
| `revoked_tokens` | jti, expires_at | jti único |

```
users 1──* expenses *──0..1 menu_items *──1 restaurants *──1 campuses
users 1──* restaurants (owner)
```

## Tests

```bash
bin/rails db:create db:schema:load RAILS_ENV=test   # solo la primera vez
bundle exec rspec
```

144 ejemplos:

| Carpeta | Contenido |
|---|---|
| `spec/requests/authorization_spec.rb` | **Autorización por endpoint**: respuesta permitida (200/201/204), **403** y **401** para locales, campus, platos, gastos y administración |
| `spec/requests/protected_endpoints_spec.rb` | Los **23 endpoints sensibles** responden 401 sin token, con token vencido, revocado o mal firmado |
| `spec/requests/auth_flow_spec.rb` | Registro → me → logout → token revocado; rol admin no autoasignable; 422 por campo |
| `spec/requests/rate_limit_spec.rb` | Rack::Attack: 429 al sexto intento sobre un correo, IP real detrás del proxy, sin bloquear a quienes comparten Wi‑Fi |
| `spec/requests/restaurants_performance_spec.rb` | Regresión de performance: los listados del catálogo no instancian platos |
| `spec/queries/` | Query object del catálogo (filtros, cercanía, scope de Pundit) |
| `spec/policies/` | Políticas Pundit para los tres roles y la propiedad |
| `spec/models/`, `spec/services/` | Validaciones, cercanía, precio más barato en SQL, recomendador y proyección mensual |
| `spec/requests/api/v1/` | Specs rswag que además generan `swagger/v1/swagger.yaml` |

Regenerar Swagger: `RAILS_ENV=test bin/rails rswag:specs:swaggerize`.

## Despliegue

Producción en el servidor del curso con **Jenkins + Docker** (`Jenkinsfile`, `Dockerfile`, `bin/docker-entrypoint`):

| Etapa | Qué hace |
|---|---|
| Test DB | Levanta `postgres:16-alpine` en la red Docker `course-net` |
| Build & Test | `bundle install`, `db:schema:load` y `rspec` dentro de `ruby:3.3.14-slim` |
| Build image | `docker build` multi-stage, sin gemas de test y con usuario no root |
| Deploy *(solo `main`)* | Contenedor `secondfood-backend` en `127.0.0.1:4106` |
| Health Check *(solo `main`)* | `GET /up` dentro del contenedor y luego por la URL pública |

- **API:** https://apisecondfood.frubilarz.cl · **Swagger:** https://apisecondfood.frubilarz.cl/api-docs
- Credenciales de Jenkins (*Secret text*): `secondfood-database-url` y `secondfood-secret-key-base` (también firma los JWT).
- Al arrancar, el contenedor corre `db:migrate`, no los seeds. Para cargar los usuarios de prueba una vez (idempotente, contraseñas conocidas: solo para la demo):
  `docker exec secondfood-backend bin/rails db:seed`

Alternativa: `render.yaml` despliega la API y PostgreSQL en [Render](https://render.com) (*New → Blueprint*).

## Flujo de trabajo

Issue → rama por funcionalidad → Pull Request con code review → CI en verde → merge a `main` → deploy con Jenkins.

**CI** (`.github/workflows/ci.yml`, en cada push y cada Pull Request):

1. dependencias (bundler con caché);
2. **RuboCop**;
3. **Brakeman** (`--exit-on-warn`) y **bundler-audit**;
4. **RSpec** contra PostgreSQL 16;
5. **build de la imagen Docker**, que debe arrancar y responder `/up`.
