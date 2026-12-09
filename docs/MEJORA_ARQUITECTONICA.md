# Mejora arquitectónica: query object para el catálogo

**Resumen:** la consulta del catálogo vivía dentro del controlador, repetida en dos acciones. Se
extrajo a un *query object* (`RestaurantsQuery`). El controlador quedó a cargo solo de HTTP, la
consulta se puede probar por separado y la optimización de performance se aplicó en una sola línea.

| | |
|---|---|
| PR | [BalanceFood-Backend #4](https://github.com/tsengian36-rgb/BalanceFood-Backend/pull/4), commit [`c327a2b`](https://github.com/tsengian36-rgb/BalanceFood-Backend/commit/c327a2b) |
| Archivos | `app/queries/restaurants_query.rb`, `app/controllers/api/v1/restaurants_controller.rb`, `spec/queries/restaurants_query_spec.rb` |
| Tipo | Extracción de *query object* (refactorización sin cambio de comportamiento) |

---

## 1. Problema identificado

`GET /api/v1/restaurants` es el endpoint más usado del sistema: lo llaman la web y la app móvil, y
tiene filtros por campus, categoría y texto, además de orden por cercanía. Toda esa lógica de
consulta estaba **dentro del controlador**, mezclada con:

- autorización;
- lectura de parámetros;
- validación de coordenadas;
- serialización.

Esto causaba cuatro problemas:

- **Baja cohesión.** El controlador decidía *cómo* consultar la base de datos: qué tablas precargar,
  cómo combinar filtros y cuándo ordenar por distancia. Esa no es su responsabilidad, que es
  traducir HTTP.
- **Duplicación.** `index` y `mine` armaban la misma consulta por separado, cada uno con su propio
  `includes(...)` y su `order(:name)`. Un cambio en cómo se carga un local había que recordarlo en
  dos lugares.
- **Difícil de probar.** La única forma de probar los filtros era con peticiones HTTP completas, con
  autenticación, serialización y JSON de por medio.
- **Parámetros sin filtrar.** Los filtros se leían directo de `params[...]`, fuera de strong
  parameters.

## 2. Situación inicial

```ruby
# app/controllers/api/v1/restaurants_controller.rb (antes)
def index
  authorize Restaurant
  scope = Restaurant.includes(:campus, :menu_items)
  scope = scope.where(campus_id: params[:campus_id]) if params[:campus_id].present?
  scope = scope.where(category: params[:category]) if params[:category].present?
  scope = scope.search(params[:q]) if params[:q].present?
  scope = coordinates? ? scope.nearest_to(params[:lat], params[:lng]) : scope.order(:name)
  render json: RestaurantSerializer.collection(scope, viewer: current_user)
end

def mine
  authorize Restaurant
  scope = policy_scope(Restaurant).includes(:campus, :menu_items).order(:name)
  render json: RestaurantSerializer.collection(scope, viewer: current_user)
end

private

def coordinates?
  params[:lat].present? && params[:lng].present? &&
    Float(params[:lat], exception: false) && Float(params[:lng], exception: false)
end
```

```mermaid
flowchart LR
  subgraph Antes
    C1[RestaurantsController#index] -->|filtros, orden, includes| DB1[(PostgreSQL)]
    C2[RestaurantsController#mine] -->|includes y orden duplicados| DB1
  end
```

## 3. Solución aplicada

Se extrajo **`RestaurantsQuery`** (`app/queries/restaurants_query.rb`), un objeto con una sola
responsabilidad: construir la consulta del catálogo a partir de filtros y de un scope inicial.

```ruby
class RestaurantsQuery
  FILTERS = %i[campus_id category q lat lng].freeze

  def initialize(filters = {}, scope: Restaurant.all, **keyword_filters)
    @filters = filters.to_h.merge(keyword_filters).symbolize_keys.slice(*FILTERS)
    @scope = scope
  end

  def call
    relation = @scope.includes(:campus).with_cheapest_price
    relation = relation.where(campus_id: @filters[:campus_id]) if @filters[:campus_id].present?
    relation = relation.where(category: @filters[:category]) if @filters[:category].present?
    relation = relation.search(@filters[:q]) if @filters[:q].present?
    coordinates? ? relation.nearest_to(@filters[:lat], @filters[:lng]) : relation.order(:name)
  end
end
```

El controlador queda en tres pasos por acción: autorizar, consultar y serializar.

```ruby
def index
  authorize Restaurant
  restaurants = RestaurantsQuery.new(catalog_filters).call
  render json: RestaurantSerializer.collection(restaurants, viewer: current_user)
end

def mine
  authorize Restaurant
  restaurants = RestaurantsQuery.new(scope: policy_scope(Restaurant)).call   # reutiliza el scope de Pundit
  render json: RestaurantSerializer.collection(restaurants, viewer: current_user)
end

def catalog_filters
  params.permit(*RestaurantsQuery::FILTERS)     # strong parameters también para los filtros
end
```

```mermaid
flowchart LR
  subgraph Después
    C[RestaurantsController<br/>autoriza · serializa] --> Q[RestaurantsQuery<br/>filtros · orden · precarga]
    P[Pundit Scope] -->|scope inicial de mine| Q
    Q --> M[Restaurant<br/>scopes: search, nearest_to, with_cheapest_price]
    M --> DB[(PostgreSQL)]
  end
```

**Cómo se probó:**

- 7 specs nuevas (`spec/queries/restaurants_query_spec.rb`) prueban la consulta **sin HTTP**:
  - sin filtros;
  - cada filtro por separado y combinados;
  - orden por cercanía con `distance_km`;
  - coordenadas inválidas o incompletas;
  - claves desconocidas ignoradas;
  - scope inicial de Pundit.
- Las specs de peticiones ya existentes siguieron en verde sin cambios, lo que confirma que el
  comportamiento es el mismo.

## 4. Beneficios obtenidos

| Beneficio | Evidencia |
|---|---|
| **Separación de responsabilidades** | El controlador ya no conoce tablas, `includes` ni órdenes: `index` y `mine` tienen 3 líneas cada uno |
| **Sin duplicación** | `mine` reutiliza la misma consulta partiendo del scope de Pundit |
| **Probable en aislamiento** | 7 specs unitarias, rápidas, sin autenticación ni JSON |
| **Seguridad** | Los filtros pasan por strong parameters (`params.permit(*RestaurantsQuery::FILTERS)`) y las claves desconocidas se descartan |
| **Facilitó la optimización de performance** | Dejar de cargar la carta fue **un cambio de una línea** en `RestaurantsQuery#call`, y llegó a la vez a `index` y a `mine` (ver [PERFORMANCE.md](PERFORMANCE.md)) |
| **Extensible** | Un filtro nuevo, por ejemplo por precio máximo, se agrega en `FILTERS` y en una línea de `call`, sin tocar el controlador |

## Contexto: capas del backend

La mejora completa la organización por capas que ya tenía la API:

| Capa | Carpeta | Responsabilidad |
|---|---|---|
| Controladores | `app/controllers/api/v1` | HTTP: parámetros, autorización y códigos de estado |
| Políticas (Pundit) | `app/policies` | Quién puede hacer qué (rol y propietario del recurso) |
| **Query objects** | `app/queries` | **Cómo se consulta un listado (filtros, orden, precarga)** |
| Servicios | `app/services` | Lógica de negocio: `MonthlySummaryService`, `BudgetRecommendationService`, `BusinessCalendar` y `JsonWebToken` |
| Serializadores | `app/serializers` | Forma del JSON, incluidos los permisos de cada recurso |
| Modelos | `app/models` | Validaciones, asociaciones y scopes reutilizables |

En el cliente móvil, todas las llamadas HTTP pasan por un único cliente, `mobile/src/api/client.js`,
que concentra:

- la URL base;
- el token JWT;
- el tiempo de espera;
- los errores normalizados (`ApiError`);
- la gestión del 401.

Las pantallas usan `mobile/src/api/endpoints.js` y nunca llaman a `fetch` directamente.
