from django.db import models


class Categoria(models.Model):
    slug = models.SlugField(max_length=40, unique=True)
    nombre = models.CharField(max_length=80)

    def __str__(self):
        return self.nombre


class Subcategoria(models.Model):
    categoria = models.ForeignKey(
        Categoria,
        on_delete=models.CASCADE,
        related_name='subcategorias',
    )
    slug = models.SlugField(max_length=40, unique=True)
    nombre = models.CharField(max_length=80)

    def __str__(self):
        return f"{self.categoria.nombre} - {self.nombre}"


class Herramienta(models.Model):
    ALIMENTACION_CHOICES = [
        ('electrica', 'Eléctrica (con cable)'),
        ('inalambrica', 'Inalámbrica (batería)'),
        ('gasolina', 'A Gasolina'),
    ]

    RIESGO_CHOICES = [
        ('bajo', 'Bajo'),
        ('medio', 'Medio'),
        ('alto', 'Alto'),
    ]

    GAMA_CHOICES = [
        ('hogar', 'Hogar / Ligera'),
        ('portatil', 'Intermedia Portátil'),
        ('potente', 'Intermedia Potente'),
        ('industrial', 'Industrial / Pesada'),
    ]

    subcategoria = models.ForeignKey(
        Subcategoria,
        on_delete=models.PROTECT,
        related_name='herramientas',
    )
    nombre = models.CharField(max_length=150, unique=True)
    marca = models.CharField(max_length=60)
    gama = models.CharField(max_length=30, choices=GAMA_CHOICES, default='hogar')
    potencia = models.CharField(max_length=60)
    alimentacion = models.CharField(max_length=20, choices=ALIMENTACION_CHOICES, default='electrica')
    nivel_riesgo = models.CharField(max_length=20, choices=RIESGO_CHOICES, default='bajo')
    precio_dia = models.DecimalField(max_digits=8, decimal_places=2)
    deposito_garantia = models.DecimalField(max_digits=8, decimal_places=2, default=500.00)
    stock = models.PositiveIntegerField(default=3)
    epp_requerido = models.CharField(max_length=200, default='Lentes de seguridad')
    descripcion = models.TextField(blank=True)

    def a_dict(self):
        return {
            "id": self.id,
            "nombre": self.nombre,
            "marca": self.marca,
            "categoria": self.subcategoria.categoria.slug,
            "categoria_nombre": self.subcategoria.categoria.nombre,
            "subcategoria": self.subcategoria.slug,
            "subcategoria_nombre": self.subcategoria.nombre,
            "gama": self.gama,
            "gama_label": self.get_gama_display(),
            "potencia": self.potencia,
            "alimentacion": self.alimentacion,
            "alimentacion_label": self.get_alimentacion_display(),
            "nivel_riesgo": self.nivel_riesgo,
            "nivel_riesgo_label": self.get_nivel_riesgo_display(),
            "precio_dia": float(self.precio_dia),
            "deposito_garantia": float(self.deposito_garantia),
            "stock": self.stock,
            "epp_requerido": self.epp_requerido,
            "descripcion": self.descripcion,
        }

    def __str__(self):
        return f"{self.nombre} ({self.marca}) - ${self.precio_dia}/día [Stock: {self.stock}]"


class Renta(models.Model):
    ESTADO_CHOICES = [
        ('Registrado', 'Registrado (Apartado)'),
        ('En curso', 'En curso / Entregado'),
        ('Devuelto', 'Devuelto y Finalizado'),
    ]

    cliente_nombre = models.CharField(max_length=150)
    clave_idempotencia = models.CharField(max_length=128, unique=True, null=True, editable=False)
    herramienta = models.ForeignKey(
        Herramienta,
        on_delete=models.PROTECT,
        related_name='rentas',
    )
    duracion_dias = models.PositiveIntegerField(default=1)
    costo_total = models.DecimalField(max_digits=10, decimal_places=2, default=0.0)
    deposito_garantia = models.DecimalField(max_digits=8, decimal_places=2, default=0.0)
    estado = models.CharField(max_length=30, choices=ESTADO_CHOICES, default='Registrado')

    confianza_modelo = models.FloatField(default=1.0)
    corregido_por_reglas = models.BooleanField(default=False)
    motivo_regla = models.TextField(blank=True)
    fecha_creacion = models.DateTimeField(auto_now_add=True)

    @property
    def codigo_folio(self):
        prefijo = self.herramienta.subcategoria.slug[:3].upper()
        periodo = self.fecha_creacion.strftime("%Y%m") if self.fecha_creacion else "202612"
        return f"{prefijo}-{periodo}-{self.id:04d}"

    def a_dict(self):
        return {
            "folio": self.id,
            "codigo_folio": self.codigo_folio,
            "cliente": self.cliente_nombre,
            "herramienta_id": self.herramienta.id,
            "herramienta": self.herramienta.nombre,
            "marca": self.herramienta.marca,
            "categoria": self.herramienta.subcategoria.categoria.slug,
            "subcategoria": self.herramienta.subcategoria.slug,
            "epp_requerido": self.herramienta.epp_requerido,
            "duracion_dias": self.duracion_dias,
            "costo_total": float(self.costo_total),
            "deposito_garantia": float(self.deposito_garantia),
            "estado": self.estado,
            "confianza_modelo": self.confianza_modelo,
            "corregido_por_reglas": self.corregido_por_reglas,
            "motivo_regla": self.motivo_regla,
            "fecha_creacion": self.fecha_creacion.strftime("%Y-%m-%d %H:%M:%S"),
        }

    def __str__(self):
        return f"{self.codigo_folio}: {self.cliente_nombre} - {self.herramienta.nombre}"
