import uuid

from django.db import models

TIPOS_ARREGLO = [
    ("ramo", "Ramo"),
    ("caja", "Caja"),
    ("centro_mesa", "Centro de mesa"),
    ("maceta", "Maceta"),
    ("corona", "Corona"),
]
FLORES_PRINCIPALES = [
    ("rosa", "Rosa"),
    ("orquidea", "Orquídea"),
    ("tulipan", "Tulipán"),
    ("girasol", "Girasol"),
    ("lilium", "Lilium"),
    ("suculenta", "Suculenta"),
]
FLORES_SECUNDARIAS = [
    ("ninguna", "Ninguna"),
    ("nube", "Nube"),
    ("eucalipto", "Eucalipto"),
    ("helecho", "Helecho"),
    ("clavel", "Clavel"),
    ("alstroemeria", "Alstroemeria"),
    ("lisianthus", "Lisianthus"),
    ("hortensia", "Hortensia"),
    ("orquidea", "Orquídea"),
]
NIVELES = [("estandar", "Estándar"), ("fragil", "Frágil"), ("especial", "Especial")]


def generar_folio():
    """8 caracteres hexadecimales en mayúsculas, p. ej. 'A3F09C1B'."""
    return uuid.uuid4().hex[:8].upper()


class Arreglo(models.Model):
    """Catálogo de la florería: lo que el cliente puede mandar."""

    nombre = models.CharField(max_length=120)
    tipo_arreglo = models.CharField(max_length=20, choices=TIPOS_ARREGLO)
    flor_principal = models.CharField(max_length=20, choices=FLORES_PRINCIPALES)
    flor_secundaria = models.CharField(
        max_length=20, choices=FLORES_SECUNDARIAS, default="ninguna"
    )
    num_tallos = models.PositiveIntegerField()
    altura_cm = models.FloatField()
    ancho_cm = models.FloatField()
    peso_kg = models.FloatField()
    florero_vidrio = models.BooleanField(default=False)
    incluye_agua = models.BooleanField(default=False)
    precio_mxn = models.DecimalField(max_digits=9, decimal_places=2)
    descripcion = models.TextField(blank=True)
    imagen_url = models.URLField(
        "URL de la imagen",
        max_length=500,
        blank=True,
        help_text="Enlace directo a una foto (.jpg/.png). Vacío = la app muestra un placeholder.",
    )

    class Meta:
        ordering = ["nombre"]

    def __str__(self):
        return self.nombre

    def a_dict(self):
        return {
            "id": self.id,
            "nombre": self.nombre,
            "tipo_arreglo": self.tipo_arreglo,
            "flor_principal": self.flor_principal,
            "flor_secundaria": self.flor_secundaria,
            "num_tallos": self.num_tallos,
            "altura_cm": self.altura_cm,
            "ancho_cm": self.ancho_cm,
            "peso_kg": self.peso_kg,
            "florero_vidrio": int(self.florero_vidrio),
            "incluye_agua": int(self.incluye_agua),
            "precio_mxn": float(self.precio_mxn),
            "descripcion": self.descripcion,
            "imagen_url": self.imagen_url,
        }

    def campos_modelo(self):
        """Los campos del arreglo que también son entradas del modelo."""
        return {
            "tipo_arreglo": self.tipo_arreglo,
            "flor_principal": self.flor_principal,
            "flor_secundaria": self.flor_secundaria,
            "num_tallos": self.num_tallos,
            "altura_cm": self.altura_cm,
            "ancho_cm": self.ancho_cm,
            "peso_kg": self.peso_kg,
            "florero_vidrio": int(self.florero_vidrio),
            "incluye_agua": int(self.incluye_agua),
            "valor_mxn": float(self.precio_mxn),
        }


class Envio(models.Model):
    """Registro de cada recomendación: qué entró, qué dijo el modelo y qué quedó."""

    folio = models.CharField(
        max_length=8, unique=True, default=generar_folio, editable=False
    )
    arreglo = models.ForeignKey(
        Arreglo, null=True, blank=True, on_delete=models.SET_NULL, related_name="envios"
    )
    entradas = models.JSONField()
    direccion = models.CharField(max_length=300, blank=True)
    traslado = models.JSONField(default=dict, blank=True)
    nivel = models.CharField(max_length=10, choices=NIVELES)
    preferido_por_modelo = models.CharField(max_length=10, choices=NIVELES)
    confianza = models.FloatField()
    corregido_por_reglas = models.BooleanField(default=False)
    motivo = models.TextField()
    ranking = models.JSONField(default=list)
    descartados = models.JSONField(default=list)
    plan = models.JSONField(default=dict)
    creado = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-creado"]
        verbose_name = "envío"
        verbose_name_plural = "envíos"

    def __str__(self):
        return f"{self.folio} · {self.nivel}"

    def a_dict(self):
        return {
            "folio": self.folio,
            "arreglo": self.arreglo.a_dict() if self.arreglo else None,
            "entradas": self.entradas,
            "direccion": self.direccion,
            "traslado": self.traslado or None,
            "nivel": self.nivel,
            "preferido_por_modelo": self.preferido_por_modelo,
            "confianza": self.confianza,
            "corregido_por_reglas": self.corregido_por_reglas,
            "motivo": self.motivo,
            "ranking": self.ranking,
            "descartados": self.descartados,
            "plan": self.plan,
            "creado": self.creado.isoformat(),
        }


class ConsultaAsistente(models.Model):
    """Bitácora del asistente: qué preguntó el comprador y qué entendió el bot.

    Sirve para revisar en el admin dónde se equivoca el clasificador y
    alimentar el dataset (preguntas_comprador.csv) con frases reales.
    """

    mensaje = models.TextField()
    intencion = models.CharField(max_length=30)
    intencion_modelo = models.CharField(max_length=30, blank=True)
    confianza = models.FloatField(default=0)
    respuesta = models.TextField()
    folio = models.CharField(max_length=8, blank=True)
    creado = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-creado"]
        verbose_name = "consulta al asistente"
        verbose_name_plural = "consultas al asistente"

    def __str__(self):
        return f"{self.intencion} · {self.mensaje[:40]}"
