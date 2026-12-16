# Proyecto 2 — Renta de Herramientas (Asistente Inteligente y Recomendador)

**Materia:** Tópicos Selectos de Tecnologías Web y Móvil  
**Profesor:** Eduardo Alcaraz  
**Alumno:** David Maldonado Barajas (22121348)  
**Tema Asignado:** Renta de herramientas (Asistente inteligente para el comprador integrado al recomendador)

---

## 1. Descripción del Proyecto

Segunda versión del sistema de renta de herramientas. Partiendo de la base del Proyecto 1, se integra un **Asistente Virtual inteligente** que atiende al comprador a través de una pantalla de chat conectada por API REST.

El sistema completo integra:

- **Backend API REST (Django + SQLite):** Catálogo relacional de **4 categorías, 8 subcategorías y 32 herramientas** 4 gamas por subcategoría: hogar, inalámbrica portátil, eléctrica potente e industrial, persistencia de rentas ligadas por `ForeignKey` con descuento y devolución real de stock (`transaction.atomic()`), idempotencia de 20s, recomendador híbrido (Árbol de Decisión + Reglas vivas de stock y seguridad) y asistente inteligente (`modelo_asistente.joblib`).
- **Frontend Cliente (Flutter Web):** Aplicación interactiva de 4 pestañas: Recomendador (con categoría/subcategoría en cascada), Catálogo (con modal de detalle completo), Buscar Folio (con registro de devolución) y el Chat del Asistente.
- **Documentación:**
  - **[PATRONES.md](./PATRONES.md):** Análisis de patrones de software actualizado (Adapter, Separación cliente/servidor, Recomendador vs. Asistente, MVC, etc.).

---

## 2. Requisitos Previos

- Python 3.10+ (o superior)
- Flutter SDK (para ejecutar el cliente web en Chrome)
- Google Chrome

---

## 3. Instalación y Ejecución

### Paso 1: Levantar el Backend (Django)

Desde una terminal, ubicarse en la carpeta `proyecto_2`:

```bash
cd proyecto_2

# 1. Crear y activar entorno virtual (opcional)
python -m venv .venv
# En Windows (PowerShell):
.\.venv\Scripts\Activate.ps1
# En Linux / macOS:
source .venv/bin/activate

# 2. Instalar dependencias
pip install -r requirements.txt

# 3. Aplicar migraciones a la base de datos
python manage.py migrate

# 4. Iniciar el servidor local
python manage.py runserver
```

El servidor web quedará activo en `http://127.0.0.1:8000/`.

---

### Paso 2: Levantar el Frontend (Flutter Web)

En **otra terminal**, dentro de la carpeta del proyecto:

```bash
cd proyecto_2/frontend_flutter

# 1. Descargar dependencias
flutter pub get

# 2. Ejecutar en el navegador (puerto fijo 3000)
flutter run -d chrome --web-port=3000
```

La aplicación abrirá Chrome automáticamente conectándose al backend en `http://127.0.0.1:8000`.

---

## 4. Endpoints Principales de la API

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

## 5. Comandos Útiles

- **Ejecutar pruebas unitarias automatizadas (13 tests):**
  ```bash
  python manage.py test
  ```
- **Cargar o restaurar el catálogo inicial con 32 herramientas:**
  ```bash
  python entrenamiento/poblar_catalogo.py
  ```
- **Reentrenar el recomendador de herramientas (Random Forest ML):**
  ```bash
  python entrenamiento/entrenar_arbol.py
  ```
- **Reentrenar el clasificador del asistente (Chat):**
  ```bash
  python entrenamiento/entrenar_asistente.py
  ```

---

## 6. Caso donde las reglas corrigen al modelo

Si un usuario selecciona **Construccion -> Demoledores**, intensidad **pesado**, en **exterior_abierto**, **3 dias** y experiencia **principiante**, el arbol de decision (`modelo_herramientas.joblib`) propone en primer lugar el **Demoledor Hexagonal Industrial 30kg** porque la carga del trabajo es pesada. Pero `rentas/reglas.py` evalua restricciones que el historial no puede garantizar en vivo, detecta que esa maquina tiene `nivel_riesgo = alto` y esta restringida para un principiante (o bien si estuviera con `stock = 0` en SQLite, o si fuera una herramienta a `gasolina` pedida para `interior_cerrado`), corrige la salida (`corregido_por_reglas = true`) y baja automaticamente a la siguiente mejor opcion segura con stock disponible en esa subcategoria, explicando el motivo y el EPP requerido.

---

## 7. Enfoque del asistente y métricas de prueba

El asistente usa un clasificador de intenciones propio entrenado offline (`entrenar_asistente.py` con `TfidfVectorizer` + `LogisticRegression` sobre `entrenamiento/preguntas_comprador.csv`), guardado en `rentas/modelo_asistente.joblib`. Al ejecutar `entrenar_asistente.py` con 90 ejemplos balanceados (15 por intención), la evaluación en prueba obtiene **89% de exactitud** (`weighted avg F1: 0.88`), mientras que `entrenar_arbol.py` (`RandomForestClassifier` sobre 440 registros) obtiene **70.0%** en prueba cruzada por el traslape realista de casos frontera.

El modelo solo clasifica la intención del mensaje (`saludo`, `catalogo`, `rastreo_folio`, `como_rentar`, `pregunta_recomendador` o `fuera_dominio`) y `rentas/asistente.py` consulta directo el ORM de Django para responder con precios, stock o folios reales. Cuando alguien pide una sugerencia o pregunta _"¿por qué me salió X?"_, el asistente no adivina la decisión del dominio sino que orienta y remite a la pestaña del **Recomendador** para que pase por el modelo y las reglas de seguridad.
