# reglas de negocio y seguridad sobre las herramientas
# (las herramientas llegan como diccionarios desde el microservicio de catalogo)


def validar_herramienta(herramienta: dict, solicitud: dict):
    area = solicitud.get("area_trabajo", "exterior_abierto")
    experiencia = solicitud.get("experiencia_usuario", "principiante")
    nombre = herramienta["nombre"]

    if herramienta["stock"] <= 0:
        return False, f"'{nombre}' está agotada en tienda (stock: 0)."

    if herramienta["alimentacion"] == "gasolina" and area == "interior_cerrado":
        return (
            False,
            f"Seguridad: '{nombre}' usa gasolina y no puede usarse en interior cerrado.",
        )

    if herramienta["alimentacion"] == "electrica" and area == "sin_corriente":
        return (
            False,
            f"Operación: '{nombre}' requiere toma de corriente eléctrica y el lugar no tiene.",
        )

    if herramienta["nivel_riesgo"] == "alto" and experiencia == "principiante":
        return (
            False,
            f"Seguridad: '{nombre}' es de riesgo alto y está restringida para principiantes.",
        )

    return True, ""


def aplicar_reglas(ranking_subcategoria: list, herramientas_por_nombre: dict, solicitud: dict):
    preferido_nombre = ranking_subcategoria[0]["opcion"]
    descartados = []

    for indice, item in enumerate(ranking_subcategoria):
        nombre = item["opcion"]
        herramienta = herramientas_por_nombre.get(nombre)
        if herramienta is None:
            continue

        viable, razon = validar_herramienta(herramienta, solicitud)
        if viable:
            corregido = indice > 0
            if corregido:
                razon_principal = descartados[0]["razon"]
                motivo = (
                    f"{razon_principal} Se asigna '{herramienta['nombre']}' "
                    f"({herramienta['stock']} disponible(s) en tienda)."
                )
            else:
                motivo = (
                    f"Sugerencia directa del modelo: '{herramienta['nombre']}' "
                    f"({herramienta['gama_label']}, {herramienta['stock']} disponible(s))."
                )
            return herramienta, corregido, motivo, item["confianza"], descartados

        descartados.append(
            {
                "opcion": nombre,
                "confianza": item["confianza"],
                "razon": razon,
            }
        )

    motivo_sin_stock = (
        f"No hay herramientas viables disponibles en esta subcategoría "
        f"(principal descartada: {preferido_nombre})."
    )
    return None, True, motivo_sin_stock, 0.0, descartados
