# Juego de Pelea

Prototipo local 2.5D en Godot 4. Dos modelos 3D pelean en un solo plano lateral, con cámara de lado y una calle 3D. Barras de vida verdes, golpes, patadas, hitstop y revancha.

La lógica de combate corre a 60 Hz fijos. Los impactos usan cajas de golpe y de daño propias; no hay física del motor para los hits.

## Cómo jugar

Abre el proyecto en Godot 4.8 (o 4.x) y ejecuta la escena principal.

| Acción | Jugador 1 | Jugador 2 |
| --- | --- | --- |
| Mover | A / D | Flechas izquierda / derecha |
| Saltar | W | Flecha arriba |
| Agacharse | S | Flecha abajo |
| Golpe | F | Num 4 |
| Patada | G | Num 5 |
| Especial | V | Num 1 |
| Bloqueo | B, o mantener atrás | Num 2, o mantener atrás |
| Revancha | Enter | Enter |

P1 es el luchador tatuado: su especial, con V, dispara las pistolas. P2 es el luchador de traje: su especial, con Num 1, llama a la patrulla y un carro de policía entra a la pelea.

Los golpes bajos se bloquean agachado. Las barricadas y el carro en los bordes son peligros del escenario: si te empujan contra ellos, hacen daño extra.

F3 muestra las cajas de golpe y de daño.

## Qué está jugable

- Combate versus local de una ronda
- Caminar, saltar, agacharse, golpe, patada, bloqueo y especiales
- Hitstop, destello de impacto, zoom en golpes fuertes
- K.O., victoria y revancha con Enter

## Qué sigue siendo provisional

- Los luchadores son modelos 3D con ropa, tatuajes y caras tomadas de las referencias; no son esculturas fotorealistas
- La calle es un escenario 3D con edificios, balcón, público, carros y postes; el público no está animado
- El sonido es un tono simple de marcador
- No hay selección de personaje, rondas múltiples ni IA
