from django.contrib import admin
from .models import Categoria, Subcategoria, Herramienta, Renta

admin.site.register(Categoria)
admin.site.register(Subcategoria)
admin.site.register(Herramienta)
admin.site.register(Renta)
