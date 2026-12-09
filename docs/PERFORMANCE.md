# Optimización de performance: catálogo de locales

**Resumen:** los listados del catálogo cargaban la carta completa de cada local solo para mostrar el
plato más barato. Ahora ese precio lo calcula PostgreSQL con un índice parcial.

Resultado medido con Postman (30 iteraciones): **−87 % en el catálogo** (128,9 → 17,0 ms) y
**−81 %** en "Cerca de mí" y en "Mis locales". Las respuestas son idénticas.

| | |
|---|---|
| Endpoints afectados | `GET /api/v1/restaurants` (con y sin filtros, con `lat/lng`) y `GET /api/v1/restaurants/mine` |
| Quién los usa | La web (catálogo, Mis locales) y la app móvil (pestaña Locales, "Cerca de mí") |
| PR | [BalanceFood-Backend #4](https://github.com/tsengian36-rgb/BalanceFood-Backend/pull/4), commit [`c5805ed`](https://github.com/tsengian36-rgb/BalanceFood-Backend/commit/c5805ed) |
| Colección Postman | [`docs/postman/BalanceFood-performance.postman_collection.json`](postman/BalanceFood-performance.postman_collection.json) |
| Evidencia | [`docs/postman/resultados/`](postman/resultados) y [`docs/postman/capturas/`](postman/capturas) |

---

## 1. Problema

Cada local del catálogo muestra su **precio más barato** ("desde $1.900"). Para obtenerlo, el
endpoint hacía lo siguiente:

```ruby
# Controlador (antes)
scope = Restaurant.includes(:campus, :menu_items)   # precarga TODOS los platos de TODOS los locales
...
# Modelo (antes)
def cheapest_price
  menu_items.select(&:available).map(&:price).min   # filtra y calcula el mínimo en Ruby
end
```

No es un N+1, porque `includes` agrupa la carga en una sola consulta. El problema es de
**procesamiento ineficiente y consultas innecesarias**. Para mostrar un número por local, la API:

- traía cada plato desde la base de datos;
- construía un objeto ActiveRecord por cada plato;
- descartaba todo salvo el mínimo.

El costo crece con *locales × platos*, aunque la respuesta tenga siempre un número por local.

## 2. Análisis

### Escenario de medición

| | |
|---|---|
| Imagen | La misma imagen Docker de producción (`RAILS_ENV=production`, Puma, PostgreSQL 16), en local |
| Datos de demostración | `bin/rails db:seed` |
| Datos de carga | `bin/rails perf:seed`: 150 locales × 40 platos, lo que simula el crecimiento del catálogo |
| Total | **154 locales y 6.015 platos** |
| Herramienta | Colección de Postman ejecutada con el Collection Runner de Postman en su versión de línea de comandos (`newman`) |
| Iteraciones | **30 por ejecución**, después de 3 iteraciones de calentamiento que no se registran |
| Login | Se hace una sola vez por ejecución, en el *pre-request* de la colección. Así no se mide ni choca con el límite de intentos |

### Lo que muestran los logs de Rails

Una petición `GET /api/v1/restaurants` produce lo siguiente (detalle en
[`resultados/antes-analisis.txt`](postman/resultados/antes-analisis.txt)):

```
Completed 200 OK in 125ms (Views: 1.4ms | ActiveRecord: 10.5ms | Allocations: 140774)
Consultas SQL: 3
  - SELECT "restaurants".* FROM "restaurants" ORDER BY "restaurants"."name" ASC
  - SELECT "campuses".* FROM "campuses" WHERE "campuses"."id" IN ($1, $2)
  - SELECT "menu_items".* FROM "menu_items" WHERE "menu_items"."restaurant_id" IN ($1, …, $154)
Objetos ActiveRecord instanciados: 6171 {"Restaurant"=>154, "Campus"=>2, "MenuItem"=>6015}
```

De esos 125 ms, solo 10,5 ms son de base de datos. El resto se va en Ruby:

- instanciar **6.015 platos** para usar 154 números;
- unas **140 mil asignaciones de memoria** por petición, que además dan trabajo al recolector de basura.

### EXPLAIN ANALYZE de la consulta de platos

El plan completo está en [`resultados/explain-antes.txt`](postman/resultados/explain-antes.txt):

```
Hash Join (actual rows=6015)
  -> Seq Scan on menu_items (actual rows=6015)
```

La base de datos devuelve las 6.015 filas completas, con todas sus columnas, en cada petición.

## 3. Solución

1. **El mínimo se calcula en SQL.** El scope `Restaurant.with_cheapest_price` agrega una subconsulta
   correlacionada en la misma consulta de locales:

   ```ruby
   scope :with_cheapest_price, lambda {
     select_with(<<~SQL.squish)
       (SELECT MIN(menu_items.price) FROM menu_items
         WHERE menu_items.restaurant_id = restaurants.id AND menu_items.available) AS cheapest_price
     SQL
   }
   ```

2. **Índice parcial** para esa subconsulta:

   ```ruby
   add_index :menu_items, %i[restaurant_id price], where: "available",
             name: "index_menu_items_on_restaurant_id_and_price_available"
   ```

   Con este índice, PostgreSQL resuelve el mínimo de cada local leyendo **una sola entrada**
   (*Index Only Scan*, `Heap Fetches: 0`). El plan está en
   [`resultados/explain-despues.txt`](postman/resultados/explain-despues.txt):

   ```
   Seq Scan on restaurants (actual rows=154)
     SubPlan -> Limit -> Index Only Scan using index_menu_items_on_restaurant_id_and_price_available
                         (actual rows=1 loops=154) Heap Fetches: 0
   ```

3. **Los listados ya no precargan la carta.** `RestaurantsQuery` usa
   `includes(:campus).with_cheapest_price` en lugar de `includes(:campus, :menu_items)`. El detalle
   del local (`GET /restaurants/:id`) sigue cargando la carta, porque ahí sí se muestra completa.

4. `select_with` conserva `restaurants.*` cuando se combina con `nearest_to` (la distancia de
   "Cerca de mí").

5. **Pruebas:**
   - el cálculo es correcto, incluidos los locales sin platos disponibles (`nil`);
   - se combina con la distancia;
   - coincide con el cálculo en memoria;
   - una prueba de regresión exige que los listados instancien **0 platos**
     (`spec/requests/restaurants_performance_spec.rb`).

## 4. Resultado

Tiempo de respuesta **promedio** por endpoint, con la misma colección, el mismo entorno y 30
iteraciones en cada ejecución:

| Endpoint | Antes | Después | Mejora |
|---|---:|---:|---:|
| `GET /restaurants` (catálogo) | 128,9 ms | **17,0 ms** | **−87 %** |
| `GET /restaurants?lat&lng` (cerca de mí) | 135,7 ms | **25,4 ms** | **−81 %** |
| `GET /restaurants?category` (filtro) | 34,2 ms | **13,1 ms** | **−62 %** |
| `GET /restaurants/mine` (admin) | 136,8 ms | **25,5 ms** | **−81 %** |
| **Promedio general** (120 peticiones) | 110 ms | **22 ms** | **−80 %** |

![Antes y después](postman/capturas/grafico-antes-despues.png)

Por petición al catálogo, en el servidor:

| | Antes | Después |
|---|---:|---:|
| Tiempo en Rails | 125 ms | **9 ms** |
| Consultas SQL | 3 | **2** |
| Objetos ActiveRecord | 6.171 | **156** |
| Asignaciones de memoria | 140.774 | **9.852** |
| Tamaño de la respuesta | 50 KB | 50 KB (idéntica) |

**Las respuestas JSON son idénticas antes y después.** Se compararon las cuatro respuestas, con los
mismos 154 precios. Las 360 aserciones de la colección pasan en las dos ejecuciones.

### Capturas de las ejecuciones

| Antes | Después |
|---|---|
| ![Antes](postman/capturas/antes-tiempos.png) | ![Después](postman/capturas/despues-tiempos.png) |

- **Salida completa del runner**, con las 30 iteraciones y el tiempo de cada petición:
  [`resultados/antes-newman.txt`](postman/resultados/antes-newman.txt) y
  [`resultados/despues-newman.txt`](postman/resultados/despues-newman.txt).
- **Promedio, mínimo, máximo y p95 por endpoint:**
  [`resultados/antes-resumen.json`](postman/resultados/antes-resumen.json) y
  [`resultados/despues-resumen.json`](postman/resultados/despues-resumen.json). Se generan con
  `node docs/postman/resumen.js <reporte-json-de-newman>`.

## Cómo reproducir la medición

### 1. Preparar la API

Con la API levantada en modo producción (por ejemplo, con la imagen Docker del proyecto):

```bash
bin/rails db:seed
bin/rails perf:seed        # 150 locales x 40 platos; bin/rails perf:clean los borra
```

### 2a. En Postman (Collection Runner)

1. **Import →** `docs/postman/BalanceFood-performance.postman_collection.json` y el entorno
   `BalanceFood-local` o `BalanceFood-produccion`.
2. **Run collection →** *Iterations* = 30 → **Run**.
3. En la pestaña de resultados, el promedio de cada request aparece en *Avg. Resp. Time*.

### 2b. En la terminal (mismo runner, sin interfaz)

```bash
npx newman run docs/postman/BalanceFood-performance.postman_collection.json \
  -e docs/postman/BalanceFood-local.postman_environment.json -n 30 \
  --reporters cli,json --reporter-json-export antes.json
node docs/postman/resumen.js antes.json
```

### 3. Medir antes y después

Para el "antes", ejecuta la colección sobre el commit
[`c327a2b`](https://github.com/tsengian36-rgb/BalanceFood-Backend/commit/c327a2b). Para el
"después", sobre [`c5805ed`](https://github.com/tsengian36-rgb/BalanceFood-Backend/commit/c5805ed).
Este último incluye la migración del índice.
