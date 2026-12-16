from django.urls import path
from . import views

urlpatterns = [
    # Estado del microservicio
    path('', views.estado_api, name='estado_api'),
    path('salud/', views.estado_api, name='salud'),

    # Catálogo y Categorías
    path('api/categorias/', views.listar_categorias, name='listar_categorias'),
    path('api/catalogo/', views.listar_catalogo, name='listar_catalogo'),
    path('api/catalogo/<int:id>/', views.detalle_herramienta, name='detalle_herramienta'),

    # Rentas con Folio y Devolución
    path('api/rentas/', views.registrar_renta, name='registrar_renta'),
    path('api/rentas/<str:folio>/', views.consultar_renta_por_folio, name='consultar_renta_por_folio'),
    path('api/rentas/<str:folio>/devolver/', views.devolver_renta, name='devolver_renta'),
]
