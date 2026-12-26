# Movimiento verificado — etapa 09

Fuente: [reglamento oficial 2026-07-01](https://wizkids.com/wp-content/uploads/2026/07/HeroClix%20Comprehensive%20Rules%2007.01.26.pdf),
enlazado por [WizKids](https://wizkids.com/heroclix/gameplay/rules-format/) y revisado
el 2026-11-16, ampliado con §15.1/27.5c el 2026-11-18. Se conserva la edición registrada. No se transcribe el reglamento.
El PDF local y su SHA-256 están registrados en MATRIZ_REGLAS_VISION.md.

## Destrucción en una intersección

Los apartados 10.4, 16.8a y 27.5d se interpretan conjuntamente. El paso diagonal
atraviesa un lado de la esquina. Si ambos lados bloqueados son equivalentes,
el reglamento consultado no especifica un desempate. GridLab deja elegir al
jugador al confirmar y vuelve a evaluar la ruta con esa elección.
En A1 → B2 → C3 → D4 sobre el bloque B2/C2/B3/C3 se convierten en escombros
B2, C3 y la lateral elegida (B3 o C2). Cancelar conserva el ensayo y el mapa.
Deshacer revierte el movimiento y los escombros en una sola operación.

## SOPORTADAS

| Condición | Decisión implementada | Fuente | Contrato |
| --- | --- | --- | --- |
| Pasos ortogonales y diagonales | Ocho direcciones, costo 1. Toques/coordenadas sin rellenar saltos; el trazo produce pasos intermedios ordenados, todos validados. Cero pasos es consultable, sin confirmación. | 10.2/10.5, p. 24 | M01–M03, indoor_movement_test |
| Presupuesto | Velocidad declarada calculada por el usuario; límite exacto permitido, exceso inválido. La distancia directa es una dimensión distinta. | 10.2, p. 24 | M01–M02, M22 |
| Obstaculizado | No añade costo ni obliga a terminar. No se aplican reglas históricas de otras ediciones. | 16.2a, p. 39 | M04 |
| Bloqueado y muros | Impiden el paso, salvo su mejora específica. | 16.3a/16.4a, p. 40 | M05–M07 |
| Esquina | Inspecciona los dos lados, ambos tramos de muros y ocupantes; toma el menos restrictivo. B/altura puede obligar a terminar. | 16.8a, p. 44 | M06–M07, M14 |
| Aliados | Puede atravesarlos; no puede terminar compartiendo casilla. | 10.7a, p. 24; 13.2, p. 35 | M08, M23 |
| Enemigos | No puede atravesarlos sin mejora. Entrar en adyacencia permite terminar, pero prohíbe continuar. | 10.7b/d, p. 25 | M09–M10, M17–M18 |
| Adyacencia | Mismo nivel y paredes/esquinas B. Separación inicial desde toda la huella; la parada durante el recorrido de una base usa la referencia elegida. La mejora no borra muros para definir adyacencia. | 6.3, p. 14; 16.4c/16.5b/16.8c, pp. 40–44; 24.2b/d, pp. 69–70 | M11, M27 |
| Borde de altura | El cruce permite entrar, pero obliga a terminar salvo transición o IM Elevación. | 16.5a, p. 41 | M12, M14 |
| Transición | Atravesar las dos casillas conectadas permite continuar. No elimina la parada al cruzar en diagonal. | 16.7b, p. 43 | M13 |
| IM Elevación | Elimina la parada por altura, conserva B, paredes y enemigos. | 27.5a, p. 86 | M14–M15 |
| IM Bloqueado | Permite atravesar B y muros, conserva altura y figuras. No permite acabar sobre B/figuras/muros. | 27.5b, p. 86; 13.2, p. 35 | M16 |
| Indoor/Outdoor | Amarillo no es muro ni añade costo. Un muro con un lado Indoor se considera interior. | 15.1/15.1c, p. 37 | indoor_movement_test |
| IM Bloqueado exterior | Atraviesa B y muros Outdoor; no ignora B/muros Indoor ni permite terminar sobre B. | 27.5c, p. 86; 13.2, p. 35 | indoor_movement_test |
| IM Destruir bloqueado | Atraviesa B/muros y los destruye inmediatamente en la simulación; confirma cambios y posición juntos. Destino destruido ya es H. | 10.4, p. 24; 27.5d, p. 86; 16.9a–b, p. 45; 17.14d, p. 51 | movement_destruction_test |
| IM Personajes | Separación automática y paso por enemigos/adyacencia sin detenerse. Conserva otros obstáculos. | 27.5e, p. 86 | M17 |
| IM Atravesar personajes | Permite pasar junto a enemigos o por ellos; sigue requiriendo separación inicial. | 27.5f, p. 86 | M09, M18 |
| Bases múltiples | Traslación de orientación fija, referencia en el ancla superior izquierda; verifica todas las partes. Formatos reconocidos de 08. Destino completo libre, dentro y a nivel uniforme. | 24.2a/d, pp. 69–70; 16.5g, p. 42 | M19–M20, M26 |
| Separación | 1d6 declarado, 4+ normal, 2+ con Plasticity y 6 frente a Plasticity salvo excepciones. El éxito permite volver a pasar junto a esos enemigos. | 10.8 y 27.1g | speed_actions_test |
| PAC de velocidad | Presupuestos, capacidades temporales, objetivos individuales y retroceso. Véase la guía de uso en README. | 12.6 y 27.1 | speed_actions_test |
| Alternativas | BFS por primer paso, máximo tres rutas con inicio diferente; costo ordenado y validación completa antes de mostrarlas. | Algoritmo del producto que usa las reglas anteriores | M22–M24 |
| Comparar posiciones | Snapshots original/futuro separados; vuelve a ejecutar visión y alcance de la ficha. No altera el escenario. | Servicios verificados de 06–08 | Estado/UI |

## NO SOPORTADAS / No evaluado

| Condición | Motivo y tratamiento |
| --- | --- |
| Separación pendiente de introducir el dado | §10.8, p. 25. No se simula una tirada ni se supone éxito. IM Atravesar no concede separación automática. IM Personajes sí está verificada. |
| Tamaños Tiny/Giant/Colossal | Perfil conservador con figuras Normal en el escenario; otras interacciones de tamaño quedan pendientes. |
| Vuelo, transporte, poderes/efectos arbitrarios | No se deducen del nombre o tamaño de base. Deben declararse como otro efecto o capacidad sin soporte. |
| Giro o elección de otra referencia de base | §24.2d mueve una referencia; no exige arrastrar rígidamente toda la base durante el trayecto. El producto verifica un subconjunto conservador: traslación fija. Si otra parte requiere una maniobra distinta se informa No evaluado, sin afirmar ilegalidad reglamentaria general. |
| Base mixta de niveles o formato no reconocido | Se preserva el dato antiguo, pero no se aprueba su movimiento. |
| Ocupación inicial incompatible / edición desconocida | Se exige corregir la posición de estudio o usar la edición registrada. |
| Partida completa y modificadores externos | La mesa resuelve los turnos, los dados y los clics de daño. El editor usa los valores de ficha y los modificadores de velocidad PAC implementados. |

Un destino sobre B, otra figura, fuera de límites o con muro interior de la base
es inválido; no se legaliza por una mejora de paso. Una ruta que continúa después
de una parada obligatoria es inválida. Una condición relevante sin soporte es
No evaluado. Los tres estados no son intercambiables.

## Búsqueda y confirmación

La búsqueda conserva prefijos que atraviesan aliados/B permitido aunque no puedan
ser destinos. No expande una parada obligatoria ni condiciones sin soporte. Una
visita que llegó detenida no descarta otra llegada que permita continuar.
Reutiliza verificaciones de aristas y adyacencia dentro de cada consulta. Devuelve
hasta tres soluciones por distinto primer paso, ordenadas por costo; no promete
enumerar todas las rutas. Si no encuentra una, informa **«No se encontró ruta
válida bajo las reglas implementadas y la velocidad declarada»**. Eso no prueba
imposibilidad bajo poderes o maniobras que el perfil no implementa.

El ensayo conserva el snapshot original, ruta y comparación en memoria. Cancelar,
volver al inicio o cerrar el informe no desplazan la figura. Cerrar el informe
permite seguir añadiendo pasos en el tablero. Confirmar exige ruta válida no vacía,
vuelve a validar el escenario vigente y aplica un comando de posición reversible.
Una edición, carga, cambio de contenido o salida de herramienta limpia el ensayo.

Con IM Destruir bloqueado la simulación modifica un mundo temporal por paso y valida
el aterrizaje después de los efectos. El buscador tiene en cuenta la destrucción en
su clave y limita a 4096 prefijos; solo devuelve rutas completas revalidadas. La barra
y el informe anticipan el plan, pero no cambian el mapa hasta Confirmar. La comparación
futura usa debris y muros retirados. Deshacer revierte todas las capas y la posición.
Cámara y selección no lo alteran. Editor mantiene el reposicionamiento libre para
montar escenarios; su herramienta Movimiento ofrece explícitamente rutas reglamentarias.

## Persistencia y pruebas

Esquema de documento 5: conserva `movementAbilities`, visión, tamaño y capas,
incluyendo `environment`, `indoorCells` y `debrisCells`. Lee 1/2/3/4/5 y exporta 5. Antes de reemplazar
1, 2, 3 o 4, guarda copia exacta `schema1-ID` / `schema2-ID` / `schema3-ID` / `schema4-ID` (también
working). Los respaldos no aparecen en biblioteca; un fallo conserva el original.
Las capas escriben esquema 4 y leen 1/2/3/4.
Ruta, alternativas y posiciones hipotéticas no se serializan ni escriben archivos.

Los casos M01–M27 son escenarios sintéticos con expectativas derivadas de los
apartados oficiales indicados, no ejemplos gráficos publicados ni reglas
inventadas por la geometría. Se ejecutan en Dart puro con
`dart run tool/verify_movement.dart` y como tests Flutter. Estado, migración, UI,
cancelación, historial y comparación tienen pruebas adicionales. Resultados,
mediciones y límites de dispositivo están en ESTADO.md.
