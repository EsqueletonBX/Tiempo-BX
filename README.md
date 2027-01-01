<img src="img/tiempo.png" width="72" alt="">

# Tiempo BX

Alternativa gratis a la app El Tiempo de Windows, para Windows 10 y 11 de 64 bits. En español e inglés y sin publicidad.

**[Descargar la última versión](https://github.com/EsqueletonBX/Tiempo-BX/releases/latest/download/TiempoBX-Instalador.exe)** | [Versiones anteriores](../../releases) | [Página](https://esqueletonbx.github.io/tiempo.html)

![Tiempo BX con el tiempo de ahora en Buenos Aires: temperatura, viento, humedad, lluvia, índice UV, nubes y sol](img/tiempo1.webp)

Muestra el tiempo de ahora, el pronóstico por hora y para 16 días, y la calidad del aire. Los datos vienen de [Open-Meteo](https://open-meteo.com/), gratis y sin cuenta.

## Qué hace

- **Pronóstico.** Temperatura, sensación térmica, viento, humedad, lluvia, índice UV, nubes, salida y puesta del sol. Las próximas 24 horas y los próximos 16 días.
- **Gráficos por hora.** Temperatura, lluvia (probabilidad y milímetros), viento con ráfagas y hacia dónde sopla, humedad y presión.
- **Cada día en detalle.** Al tocar un día se ven sus horas, la lluvia, el viento, el sol, las horas de sol y la humedad.
- **Calidad del aire.** Índice europeo y de EE. UU., partículas, ozono y gases. El polen de los próximos días, donde Open-Meteo tiene datos (por ahora, Europa).
- **Varias ciudades.** Se buscan por el nombre (por ejemplo «Córdoba, Argentina») o con la ubicación de Windows. La primera es la principal.
- **La temperatura junto a la hora.** El ícono de la barra de tareas muestra los grados de la ciudad principal.
- **Avisos de lluvia.** Por ejemplo: «Va a llover hoy a las 17:30». Mira las próximas 12 horas de la ciudad principal. Se preguntan la primera vez que lo abrís y se apagan en Ajustes.

![El gráfico de las próximas 24 horas y los próximos días](img/tiempo2.webp)

Arriba del gráfico elegís qué ver: temperatura, lluvia, viento, humedad o presión. Al tocar un día se abre su detalle.

![Calidad del aire en Buenos Aires: índice, contaminantes y las próximas horas](img/tiempo3.webp)

La calidad del aire, con los contaminantes y cómo va a estar en las próximas horas.

## Atajos

| Tecla | Qué hace |
|---|---|
| F5 o Ctrl+R | Actualizar |
| Ctrl+F | Buscar una ciudad |
| ↑ · ↓ | Ciudad anterior y siguiente |
| ← · → | Día anterior y siguiente, en el detalle de un día |
| Esc | Volver del detalle de un día |
| Ctrl+, | Ajustes |

## Qué podés cambiar en Ajustes

- **Unidades.** °C o °F; km/h, m/s, mph o nudos; milímetros o pulgadas.
- **Avisos.** Avisar si va a llover, la temperatura junto a la hora y abrir con Windows.
- **Pronóstico.** Cada cuánto se actualiza y si usa la ubicación de Windows.
- **Apariencia.** Tema oscuro, claro o el de Windows. Color de acento: el de Windows o uno de los catorce que trae. Cada programa empieza con su propio color, el mismo de su página. Material de la ventana: Mica, Mica Alt, Acrílico, Sólido o HyperGlass, con su transparencia, el tono del fondo y el origen del efecto.
- **Tamaño y letra.** El tamaño de la interfaz, la letra de los menús nítida o suave, la letra más gruesa y qué tan gruesa (semi negrita, negrita o extra negrita), el tamaño de la letra y las animaciones.
- **Idioma y actualizaciones.** Español o inglés, y cada cuánto busca una versión nueva.

## Cómo se instala

1. Descargá `TiempoBX-Instalador.exe`.
2. Abrilo y tocá **Instalar**. No pide permisos de administrador.

Está hecho en AutoHotkey 2.0.35 y compilado a .exe: no hace falta tener AutoHotkey instalado.

## Preguntas frecuentes

**¿De dónde salen los datos?**

De [Open-Meteo](https://open-meteo.com/), que junta los modelos de los servicios meteorológicos de cada país. Es gratis y no hace falta cuenta. La calidad del aire viene de CAMS (Copernicus), a través de Open-Meteo.

**¿Por qué no veo el polen?**

Porque Open-Meteo solo tiene datos de polen para Europa. En otros lugares, la sección lo dice en lugar de mostrar valores.

**¿Tengo que dejarlo abierto para los avisos?**

No. Al cerrar la ventana queda junto a la hora, con la temperatura en el ícono, y sigue avisando. Si preferís que se cierre del todo, se cambia en Ajustes.

**El navegador o Windows me muestra una advertencia**

Pasa con programas nuevos que no tienen una firma digital paga. En Edge, abrí los tres puntos de la descarga y elegí «Conservar». Si aparece «Windows protegió su PC», tocá «Más información» y «Ejecutar de todas formas». Hacelo solo si lo bajaste de esqueletonbx.github.io o de los repositorios de EsqueletonBX en GitHub.

**¿Qué datos envía?**

Para traer el pronóstico se manda la ubicación de cada ciudad a Open-Meteo. Si usás la ubicación de Windows, se manda redondeada a 1 km, y el nombre del lugar se pide a [OpenStreetMap](https://www.openstreetmap.org/copyright) (Nominatim). Además se conecta a GitHub para ver si hay una versión nueva.

## Datos

El pronóstico viene de [Open-Meteo.com](https://open-meteo.com/), con licencia [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). La calidad del aire, de Open-Meteo con datos de CAMS (Copernicus).

## Firma y privacidad

[Firma digital](https://esqueletonbx.github.io/firma.html) · [Política de privacidad](https://esqueletonbx.github.io/privacidad.html)

## Los otros programas

- [Calculadora BX](https://github.com/EsqueletonBX/Calculadora-BX): alternativa a la Calculadora de Windows
- [Bloc BX](https://github.com/EsqueletonBX/Bloc-BX): alternativa al Bloc de notas de Windows
- [Grabadora BX](https://github.com/EsqueletonBX/Grabadora-BX): alternativa a la Grabadora de sonidos de Windows
- [Ejecutar BX](https://github.com/EsqueletonBX/Ejecutar-BX): alternativa al Ejecutar de Windows
- [Reloj BX](https://github.com/EsqueletonBX/Reloj-BX): alternativa al Reloj de Windows
- [Reproductor BX](https://github.com/EsqueletonBX/Reproductor-BX): alternativa al Reproductor multimedia de Windows

Hecho por mí (EsqueletonBX) con AutoHotkey 2.0.35.
