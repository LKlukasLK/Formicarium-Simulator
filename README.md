# Criar Hormigas (Formicarium Simulator)

Juego de simulación en 3D y primera persona sobre la afición de criar hormigas, hecho con **Godot 4.3**.

Busca reinas en el jardín según la estación y el tiempo, críalas en casa en tubos de ensayo y hormigueros, vende colonias en el mercado del pueblo, cumple encargos de los vecinos y cruza especies para crear 10 hormigas que no existen en la vida real. El final llega al criar la *Formica prismatica*, la hormiga arcoíris.

## Cómo abrirlo

1. Instala [Godot 4.3](https://godotengine.org/download/archive/4.3-stable/) (versión estándar, no .NET).
2. Abre Godot, pulsa **Importar** y elige el archivo `project.godot` de esta carpeta.
3. Pulsa **F5** para jugar.

## Controles

| Tecla | Acción |
|---|---|
| Ratón / WASD | Mirar / andar |
| C | Agacharse |
| Rueda o Z / X | Lupa |
| E | Levantar piedras, hablar, usar el mercado; en casa: tubos, reinas, cuidados y mesa de cruces |
| F | Capturar una hormiga |
| L / M | Flexo / manta térmica |
| V | En casa: observar de cerca un tubo u hormiguero (arrastrar para girar, rueda para acercar, Espacio para ver la zona de forrajeo) |
| Tab | Enciclopedia ([H] especies híbridas) |
| T / J / K | Tienda / misiones (elige el objetivo con [Seguir]) / árbol de cruces |
| O | Ocultar o mostrar el objetivo |
| P, + / − | Pausa y velocidad del tiempo |
| F5 / F9 | Guardar / cargar |

## Estructura

- `data/`: datos del juego que se pueden ajustar sin tocar la lógica (especies, híbridas, economía, encargos, misiones, tienda, diálogos, tutorial).
- `autoload/`: estado de la partida (`game_state.gd`) e interfaz común (`hud.gd`).
- `scenes/`: jardín, casa, pueblo, hormigas y jugador. Casi todo se construye por código.
- `scripts/`: simulación de las colonias (`colony.gd`), paneles de la interfaz y texturas procedurales.
- `tests/`: pruebas automáticas. Ejemplo: `godot --headless res://tests/test_progress.tscn`.

## Exportar

Hay presets para **Windows**, **macOS** y **Linux** en `export_presets.cfg`. Necesitas las plantillas de exportación de Godot 4.3 (*Editor → Gestionar plantillas de exportación*).

## Autor

Lucas Padilla Pacheco.
