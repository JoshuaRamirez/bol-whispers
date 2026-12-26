-- esMX.lua: the words that differ in the Latin American Spanish client. Loaded after
-- esES.lua, which a Latin American client also reads; only the keys below differ.

local _, NS = ...

NS.AddLocale("esMX", {
	SET_ALERT_LEADS_TIP = "Apagado: las respuestas a los susurros de reclutamiento cuentan solo en su pestaña, no en el ícono del minimapa.",
	SET_FLASH = "Hacer parpadear el ícono del juego cuando está en segundo plano",
	SET_FLASH_TIP = "El ícono de la barra de tareas o del Dock parpadea con un susurro nuevo.",
	SET_INTRO = "Todos los susurros, una conversación por persona, con vistas. Ábrelo con el ícono del minimapa, /bolw o una tecla asignada en Asignación de teclas > Accesorios.",
	WN_ICON = "El botón ancho de Susurros es ahora un **ícono en el minimapa**. El número indica tus mensajes **no leídos** de personas conectadas, y brilla mientras haya alguno.",
})
