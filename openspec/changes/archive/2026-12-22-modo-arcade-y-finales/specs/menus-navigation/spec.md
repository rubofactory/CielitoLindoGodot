## ADDED Requirements

### Requirement: Final del modo historia
La pantalla final del modo historia SHALL mostrar una imagen y el texto de despedida de la versión (el de la versión de pago o el de la gratuita, que invita a comprar la completa), traducido. El texto SHALL aparecer letra a letra como en la introducción: empieza 1 s después de abrirse la pantalla, a una letra cada 0,07 s.

#### Scenario: Final de la versión de pago
- **WHEN** se abre la pantalla final en la versión de pago con el idioma en castellano
- **THEN** el texto "Has sido una buena ayuda y Muerte puede volver a la fiesta. ¡Gracias por jugar!" aparece letra a letra

#### Scenario: Final de la versión gratuita
- **WHEN** se abre la pantalla final de la versión gratuita
- **THEN** el texto invita a comprar la versión completa

### Requirement: Salir del final del modo historia
En la pantalla final del modo historia, `Enter` o el botón principal SHALL cargar el título 0,5 s después, una sola vez, aunque el texto no haya terminado. `Escape` no SHALL hacer nada en esta pantalla.

#### Scenario: Enter en el final
- **WHEN** el jugador pulsa `Enter` en la pantalla final
- **THEN** 0,5 s después aparece el título

#### Scenario: Escape en el final
- **WHEN** el jugador pulsa `Escape` en la pantalla final
- **THEN** la pantalla final sigue abierta
