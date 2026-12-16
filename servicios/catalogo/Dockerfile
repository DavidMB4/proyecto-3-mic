FROM python:3.13-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
ENV CATALOGO_DB=/data/db.sqlite3
EXPOSE 8001
# La carga solo crea los registros faltantes y conserva el stock del volumen.
CMD ["sh", "-c", "mkdir -p /data && python manage.py migrate && python rentas/poblar_catalogo.py && python manage.py runserver 0.0.0.0:8001"]
