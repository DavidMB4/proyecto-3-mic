FROM python:3.13-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
ENV CATALOGO_DB=/data/db.sqlite3
EXPOSE 8001
# migra, carga el catalogo inicial (update_or_create, no duplica) y levanta el servicio
CMD ["sh", "-c", "mkdir -p /data && python manage.py migrate && python rentas/poblar_catalogo.py && python manage.py runserver 0.0.0.0:8001"]
