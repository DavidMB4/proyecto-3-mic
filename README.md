# Proyecto 2 — Renta de Herramientas (Asistente Inteligente y Recomendador)

**Materia:** Tópicos Selectos de Tecnologías Web y Móvil  
**Profesor:** Eduardo Alcaraz  
**Alumnos:**
David Maldonado Barajas (22121348)
Aldo Noe Pacheco Gaona (22121333)
Axel Yael Zambrano Flores (22121311)
José Iván Silva Espinoza (22121349)

**Tema Asignado:** Renta de herramientas (Asistente inteligente para el comprador integrado al recomendador) con microservicios

---

## 1. Descripción del Proyecto

Segunda versión del sistema de renta de herramientas. Partiendo de la base del Proyecto 1, se integra un **Asistente Virtual inteligente** que atiende al comprador a través de una pantalla de chat conectada por API REST.

El sistema completo integra:

- **Backend en microservicios.** Django y SQLite administran 4 categorías, 8 subcategorías, 32 herramientas, rentas y devoluciones. El recomendador combina Random Forest con reglas de disponibilidad y seguridad. El asistente clasifica preguntas y consulta el catálogo por HTTP.
- **Frontend Cliente (Flutter Web):** Aplicación interactiva de 4 pestañas: Recomendador (con categoría/subcategoría en cascada), Catálogo (con modal de detalle completo), Buscar Folio (con registro de devolución) y el Chat del Asistente.
- **Documentación:**
  - **[PATRONES.md](./PATRONES.md):** Análisis de patrones de software actualizado (Adapter, Separación cliente/servidor, Recomendador vs. Asistente, MVC, etc.).

---

## 2. Arquitectura de microservicios

El monolito Django se separó en **4 servicios independientes**. Cada uno tiene su propio proceso, puerto, dependencias y responsabilidad, y se comunican por **HTTP/JSON**:

```
                       ┌──────────────────────────┐
  Flutter (Chrome) ──► │  API Gateway  :8000      │  (FastAPI) único punto de entrada + CORS
                       └─────┬──────────┬─────────┘
          /api/catalogo,     │          │ /api/recomendar      /api/asistente
          /api/categorias,   │          ▼                            │
          /api/rentas        │   ┌───────────────────┐               ▼
                             │   │ Recomendador :8002│     ┌──────────────────┐
                             ▼   │ Random Forest +   │     │ Asistente :8003  │
                 ┌──────────────┐│ reglas seguridad  │     │ TF-IDF + LogReg  │
                 │ Catálogo y   │└────────┬──────────┘     └────────┬─────────┘
                 │ Rentas :8001 │◄────────┴── stock vivo ───────────┘ catálogo / folios
                 │ Django+SQLite│  (único dueño de la base de datos)
                 └──────────────┘
```

| Microservicio         | Carpeta                  | Puerto | Tecnología             | Responsabilidad                                                                                                                |
| :-------------------- | :----------------------- | :----- | :--------------------- | :----------------------------------------------------------------------------------------------------------------------------- |
| **Catálogo y Rentas** | `servicios/catalogo`     | 8001   | Django + SQLite        | Categorías, herramientas, stock, rentas, folios y devoluciones. Es el **único** que toca la base de datos.                     |
| **Recomendador**      | `servicios/recomendador` | 8002   | FastAPI + scikit-learn | Carga `modelo_herramientas.joblib`, arma el ranking y aplica las reglas de seguridad y stock (pide el stock vivo al catálogo). |
| **Asistente**         | `servicios/asistente`    | 8003   | FastAPI + scikit-learn | Carga `modelo_asistente.joblib`, detecta la intención del chat y consulta catálogo/folios al servicio de catálogo.             |
| **API Gateway**       | `servicios/gateway`      | 8000   | FastAPI + httpx        | Recibe todo lo del frontend y lo enruta al servicio correcto. Si un servicio está caído responde `503` sin tumbar a los demás. |

Flutter usa el Gateway en `http://127.0.0.1:8000`. En modo local se inicia un proceso de cada servicio. Docker Compose inicia tres réplicas del recomendador, dos del asistente, un catálogo y un gateway. Solo publica el puerto 8000.

---

## 3. Requisitos Previos

- Python 3.11 o posterior y Django 5.1 o posterior dentro de la serie 5.
- Flutter SDK (para ejecutar el cliente web en Chrome)
- Google Chrome
- Docker (opcional, solo para la alternativa con `docker compose`)

---

## 4. Instalación y Ejecución

### Paso 1: Instalar dependencias (una sola vez)

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
```

El `requirements.txt` de la raíz incluye los de los 4 servicios; cada servicio tiene además el suyo.

### Paso 2: Levantar los microservicios

**Opción A, automática (Windows).** El script aplica las migraciones, completa el catálogo y abre una ventana por servicio. Cada carga crea únicamente los registros faltantes. Los cambios de existencias y precios se conservan.

```powershell
.\iniciar_microservicios.ps1
```

**Opción B, manual:** abre 4 terminales, ve a la raíz del proyecto en cada una y activa el entorno (`.\.venv\Scripts\Activate.ps1`):

```powershell
# Terminal 1 - Catálogo y Rentas (primero, los demás dependen de él)
cd servicios\catalogo
python manage.py migrate
python rentas\poblar_catalogo.py
python manage.py runserver 127.0.0.1:8001

# Terminal 2 - Recomendador
cd servicios\recomendador
uvicorn main:app --port 8002

# Terminal 3 - Asistente
cd servicios\asistente
uvicorn main:app --port 8003

# Terminal 4 - API Gateway
cd servicios\gateway
uvicorn main:app --port 8000
```

**Opción C, Docker:** `docker compose up --build`

Consulta `http://127.0.0.1:8000/salud`. El gateway informa `activo` si todos los servicios responden, `degradado` si alguno falla y `no disponible` con HTTP 503 si fallan todos. Comprueba una instancia por servicio en cada consulta. En Docker, `docker compose ps` muestra la salud de cada contenedor. Los identificadores de instancia cambian cuando se reinicia el proceso. Las direcciones directas como `http://127.0.0.1:8002/docs` corresponden al modo local.

### Paso 3: Levantar el Frontend (Flutter Web)

```bash
cd frontend_flutter
flutter pub get
flutter run -d chrome --web-port=3000
```

### Variables de entorno (opcionales)

| Variable | Usada por | Valor por defecto |
| :-- | :-- | :-- |
| `CATALOGO_URL` | recomendador, asistente, gateway | `http://127.0.0.1:8001` |
| `RECOMENDADOR_URL` | gateway | `http://127.0.0.1:8002` |
| `ASISTENTE_URL` | gateway | `http://127.0.0.1:8003` |
| `CATALOGO_DB` | catálogo | `servicios/catalogo/db.sqlite3` |
| `CATALOGO_TIMEOUT` | recomendador, asistente | 4 segundos por operación HTTP |
| `GATEWAY_TIMEOUT` | gateway | 12 segundos en total, frente a 15 en Flutter |
| `GATEWAY_REINTENTOS` | gateway | 2 intentos totales ante fallos de conexión |

---

## 5. Endpoints Principales de la API (a través del Gateway :8000)

| Método | Endpoint                        | Descripción                                                                        |
| :----- | :------------------------------ | :--------------------------------------------------------------------------------- |
| `GET`  | `/api/categorias/`              | Retorna las 4 categorías con sus 8 subcategorías.                                  |
| `GET`  | `/api/catalogo/`                | Retorna el inventario completo de 32 herramientas reales con stock vivo.           |
| `GET`  | `/api/catalogo/<id>/`           | Detalle completo de una herramienta (potencia, riesgo, depósito, EPP).             |
| `POST` | `/api/recomendar/`              | Recibe datos del trabajo y devuelve ranking de la subcategoría (ML + Reglas).      |
| `POST` | `/api/rentas/`                  | Aparta la herramienta, descuenta 1 al stock y genera folio único.                  |
| `GET`  | `/api/rentas/<folio>/`          | Consulta el detalle, costo, depósito y estado de una orden por su folio.           |
| `POST` | `/api/rentas/<folio>/devolver/` | Marca la renta como devuelta y libera +1 al stock en tienda.                       |
| `POST` | `/api/asistente/`               | Recibe el mensaje del chat, detecta la intención y responde orientando al usuario. |

---

### Reintentos y control de inventario

Flutter envía una cabecera `Idempotency-Key` en `POST /api/rentas/` y reutiliza la clave cuando reintenta la misma confirmación en pantalla. La clave queda asociada a la renta. Una operación nueva debe usar una clave nueva.

- La primera confirmación devuelve HTTP 201. Un reintento con los mismos datos devuelve HTTP 200 y el mismo folio, incluso si se agotó el stock.
- Reutilizar la clave con otros datos o después de una devolución devuelve HTTP 409. El cliente puede iniciar otro apartado con una clave nueva.
- Sin clave, se conserva la protección de 20 segundos para el mismo nombre, herramienta y duración. Se excluyen las rentas devueltas.
- SQLite usa `BEGIN IMMEDIATE` antes de revisar el inventario. La comprobación del duplicado, el descuento y la creación de la renta se confirman juntos. Las devoluciones repetidas reponen una sola unidad.

## 6. Comandos Útiles

- **Pruebas automatizadas** (cada servicio tiene las suyas; los servicios de ML usan un catálogo simulado y no necesitan que el catálogo esté encendido):
  ```powershell
  Push-Location servicios\catalogo
  python manage.py test
  Pop-Location
  foreach ($servicio in 'recomendador', 'asistente', 'gateway') {
      Push-Location "servicios\$servicio"
      python -m unittest discover tests
      Pop-Location
  }
  Push-Location frontend_flutter
  flutter test
  Pop-Location
  ```
- **Completar el catálogo inicial conservando los datos existentes**
  ```bash
  cd servicios/catalogo && python rentas/poblar_catalogo.py
  ```
- **Reentrenar el recomendador (Random Forest):**
  ```bash
  python servicios/recomendador/entrenamiento/entrenar_arbol.py
  ```
- **Reentrenar el clasificador del asistente (Chat):**
  ```bash
  python servicios/asistente/entrenamiento/entrenar_asistente.py
  ```

---

## 7. Caso donde las reglas corrigen al modelo

Si un usuario selecciona **Construccion -> Demoledores**, intensidad **pesado**, en **exterior_abierto**, **3 dias** y experiencia **principiante**, el arbol de decision (`modelo_herramientas.joblib`) propone en primer lugar el **Demoledor Hexagonal Industrial 30kg** porque la carga del trabajo es pesada. Pero `servicios/recomendador/reglas.py` evalua restricciones que el historial no puede garantizar en vivo, detecta que esa maquina tiene `nivel_riesgo = alto` y esta restringida para un principiante (o bien si estuviera con `stock = 0` en el servicio de catálogo, o si fuera una herramienta a `gasolina` pedida para `interior_cerrado`), corrige la salida (`corregido_por_reglas = true`) y baja automaticamente a la siguiente mejor opcion segura con stock disponible en esa subcategoria, explicando el motivo y el EPP requerido.

---

## 8. Enfoque del asistente y métricas de prueba

El asistente usa un clasificador de intenciones propio entrenado offline (`entrenar_asistente.py` con `TfidfVectorizer` + `LogisticRegression` sobre `servicios/asistente/entrenamiento/preguntas_comprador.csv`), guardado en `servicios/asistente/modelo_asistente.joblib`. Al ejecutar `entrenar_asistente.py` con 90 ejemplos balanceados (15 por intención), la evaluación en prueba obtiene **89% de exactitud** (`weighted avg F1: 0.88`), mientras que `entrenar_arbol.py` (`RandomForestClassifier` sobre 440 registros) obtiene **70.0%** en prueba cruzada por el traslape realista de casos frontera.

El modelo solo clasifica la intención del mensaje (`saludo`, `catalogo`, `rastreo_folio`, `como_rentar`, `pregunta_recomendador` o `fuera_dominio`) y `servicios/asistente/asistente.py` le pide al microservicio de catálogo (por HTTP) los datos para responder con precios, stock o folios reales. Cuando alguien pide una sugerencia o pregunta _"¿por qué me salió X?"_, el asistente no adivina la decisión del dominio sino que orienta y remite a la pestaña del **Recomendador** para que pase por el modelo y las reglas de seguridad.
