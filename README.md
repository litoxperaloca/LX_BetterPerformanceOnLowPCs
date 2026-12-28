# LX Better Performance on Low PCs [B42]

`Project Zomboid B42.21+` · `v0.3.0` · `CC0`

[English](#english) · [Español](#español) · [Русский](#русский)

## English

A corpse cap for modest PCs. On a real machine, 29.6% of all frozen frame time happened with a median of 111 corpses on screen, and Build 42 only removes them after nine in-game days.

- **Removes the farthest corpses near the players**, a few per tick, until the number you chose is left. Nothing closer than 6 tiles is touched.
- **Only when the game runs slow.** It waits for 3 seconds below the FPS you set. You can turn that off and always keep the cap.
- **Keeps loot.** A body with anything besides the clothes it wears stays: a weapon stuck in it, a backpack, or what you found when searching it. What you have not searched yet does not count.
- **Counts every local player**, with the floors below and the one above.
- **Costs next to nothing.** It does not look again unless zombies died or someone moved to another area.

It comes switched **off**: Options → MODS → **LX Better Performance**. Removing corpses also changes flies and corpse sickness. It does nothing on a server.

**Known limits.** Verified offline with the game's Lua engine; the FPS gain has not been measured in a real game yet.

## Español

Un tope de cadáveres para PCs modestas. En una máquina real, el 29,6% del tiempo de cuadros congelados ocurrió con una mediana de 111 cadáveres en pantalla, y Build 42 recién los borra a los nueve días de juego.

- **Saca los cadáveres más lejanos cerca de los jugadores**, de a pocos por tick, hasta dejar el número que elegiste. Nada a menos de 6 casillas se toca.
- **Solo cuando el juego va lento.** Espera 3 segundos por debajo de los FPS que elijas. Se puede apagar eso y mantener el tope siempre.
- **Conserva el loot.** Un cuerpo con algo más que la ropa puesta se queda: un arma clavada, una mochila o lo que encontraste al revisarlo. Lo que todavía no revisaste no cuenta.
- **Cuenta a todos los jugadores locales**, con los pisos de abajo y el de arriba.
- **Casi no cuesta nada.** No vuelve a mirar si no murieron zombis ni se movió nadie a otra zona.

Viene **apagado**: Opciones → MODS → **LX Mejor rendimiento**. Sacar cadáveres también cambia las moscas y la enfermedad por cuerpos. En un servidor no hace nada.

**Límites conocidos.** Verificado fuera del juego con su motor de Lua; todavía no se midió en partida cuántos FPS se ganan.

## Русский

Предел числа трупов для скромных ПК. На реальной машине 29,6% времени застывших кадров приходилось на случаи с медианой в 111 трупов на экране, а Build 42 убирает их только через девять игровых дней.

- **Удаляет самые дальние трупы рядом с игроками**, понемногу за тик, пока не останется выбранное число. Ближе 6 клеток ничего не трогает.
- **Только когда игра тормозит.** Ждёт 3 секунды ниже заданного FPS. Это можно отключить.
- **Сохраняет лут.** Тело, на котором есть что-то кроме надетой одежды, остаётся. Необысканное не считается.
- **Учитывает всех локальных игроков**, вместе с этажами ниже и одним выше.

По умолчанию **выключен**: Настройки → МОДЫ → **LX Лучшая производительность**. На сервере ничего не делает.

## Licencia

CC0 1.0: dominio público. Ver `LICENSE`.

## Desarrollo

Los textos salen de `textos.json`; los `UI.json` y `LXPERF_Notice.lua` los escribe `_claude_work/scripts/comun.py`. La prueba es `_claude_work/tests/corpse_cap_test.lua`.
