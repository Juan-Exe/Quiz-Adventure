"""Descriptivos poblacionales de valores individuales. Redondear solo al presentar."""
from statistics import mean, median, multimode, pstdev


def resumen(valores):
    modas = sorted(multimode(valores)) if len(set(valores)) < len(valores) else []
    return dict(n=len(valores), media=mean(valores) if valores else None,
                mediana=median(valores) if valores else None,
                moda=modas[0] if len(modas) == 1 else None, modas=modas,
                minimo=min(valores, default=None), maximo=max(valores, default=None),
                desviacion_estandar=pstdev(valores) if valores else None,
                motivo=None if valores else "sin_observaciones")


def motivo_grupo(datos, minimo):
    if not datos["n"]:
        return "sin_observaciones"
    if datos["n"] < minimo:
        return "observaciones_insuficientes"
    if not datos["desviacion_estandar"]:
        return "desviacion_cero"
    return None


def z(valor, datos, minimo):
    if valor is None or motivo_grupo(datos, minimo):
        return None
    return (valor-datos["media"])/datos["desviacion_estandar"]
