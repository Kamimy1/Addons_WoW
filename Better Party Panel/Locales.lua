-- Better Party Panel - Localization
-- Spanish for esES/esMX clients, English for everything else.
local ADDON_NAME, ns = ...

local L = {
    TITLE            = "Better Party Panel",

    -- Panel
    SECTION_MARKERS  = "Target markers",
    SECTION_WORLD    = "World markers",
    SECTION_ACTIONS  = "Actions",
    CLEAR_MARKER     = "Clear marker",
    CLEAR_WORLD      = "Clear all world markers",
    READY            = "Ready",
    ROLES            = "Roles",
    PULL             = "Pull 10",
    PULL_TITLE       = "Pull timer",
    TO_RAID          = "To raid",
    TO_PARTY         = "To party",
    LEAVE            = "Leave group",
    PINGS            = "Pings",
    PINGS_TITLE      = "Restrict pings to",
    PINGS_ALL        = "All",
    PINGS_LEAD       = "Leader",
    PINGS_ASSIST     = "Assists",
    PINGS_TANKHEAL   = "Tank/Heal",

    TIP_MARKER       = "Puts this marker on your current target (click again to remove it).",
    TIP_CLEAR_MARKER = "Removes the marker from your current target.",
    TIP_WORLD        = "Left click: place on the ground.\nRight click: remove it.",
    TIP_CLEAR_WORLD  = "Removes every world marker.",
    TIP_READY        = "Starts a ready check.",
    TIP_ROLES        = "Asks everyone to confirm their role.",
    TIP_PULL         = "Left click: 10 second countdown.\nRight click: cancel it.",
    TIP_CONVERT      = "Group leader only.",
    TIP_PINGS        = "Click to change who can ping. Group leader only.",
    TIP_DRAG         = "Drag this bar to move the panel.",
    TIP_LOCKED       = "Position locked (unlock it in the options).",
    TIP_OPTIONS      = "Right click: options.",

    -- Messages
    NO_TARGET        = "You need a target first.",
    NEED_LEAD        = "You need to be the group leader (or an assistant in a raid).",
    NEED_LEADER      = "You need to be the group leader.",
    NEED_GROUP       = "You need to be in a group.",
    TOO_MANY         = "A raid with more than 5 players can't become a party.",
    ROLES_UNAVAILABLE = "Role poll only works if you're the leader of a group you formed yourself (not dungeon finder or follower dungeons).",
    LOCKED           = "Position locked.",
    UNLOCKED         = "Position unlocked: drag the title bar to move the panel.",
    RESET_DONE       = "Settings restored.",
    COMBAT_BLOCKED   = "You can't do that during combat.",
    HELP             = "Commands: /bpp (options), /bpp lock, /bpp show, /bpp reset",

    -- Options
    OPT_SUBTITLE     = "A clean, movable replacement for Blizzard's party panel.",
    OPT_LOCK         = "Lock position",
    OPT_ALWAYS_SHOW  = "Always show (also when not in a group)",
    OPT_HIDE_BLIZZ   = "Hide Blizzard's original panel",
    OPT_SIZE         = "Size",
    OPT_RESET        = "Reset everything",
    OPT_GUIDE_HEADER = "How to use it",
    OPT_GUIDE        = "- Drag the panel's title bar to move it.\n" ..
                       "- The \"-\" button on the title bar collapses/expands it.\n" ..
                       "- Right click the title bar to open these options.\n" ..
                       "- Hover any button to see what it does.\n" ..
                       "- Not in a group? Tick \"Always show\" to place it.\n\n" ..
                       "Note: the panel can't be moved or resized during combat (Blizzard restriction).",
}

local locale = GetLocale()
if locale == "esES" or locale == "esMX" then
    L.SECTION_MARKERS  = "Marcas de objetivo"
    L.SECTION_WORLD    = "Marcadores de suelo"
    L.SECTION_ACTIONS  = "Acciones"
    L.CLEAR_MARKER     = "Quitar marca"
    L.CLEAR_WORLD      = "Quitar todos los marcadores de suelo"
    L.READY            = "Listos"
    L.ROLES            = "Roles"
    L.PULL             = "Pull 10"
    L.PULL_TITLE       = "Cuenta atrás"
    L.TO_RAID          = "A banda"
    L.TO_PARTY         = "A grupo"
    L.LEAVE            = "Abandonar grupo"
    L.PINGS            = "Avisos"
    L.PINGS_TITLE      = "Restringir avisos a"
    L.PINGS_ALL        = "Todos"
    L.PINGS_LEAD       = "Líder"
    L.PINGS_ASSIST     = "Asist."
    L.PINGS_TANKHEAL   = "Tank/Heal"

    L.TIP_MARKER       = "Pone esta marca en tu objetivo actual (otro clic la quita)."
    L.TIP_CLEAR_MARKER = "Quita la marca de tu objetivo actual."
    L.TIP_WORLD        = "Clic izquierdo: colocarlo en el suelo.\nClic derecho: quitarlo."
    L.TIP_CLEAR_WORLD  = "Quita todos los marcadores de suelo."
    L.TIP_READY        = "Lanza una comprobación de listos."
    L.TIP_ROLES        = "Pide a todos que confirmen su rol."
    L.TIP_PULL         = "Clic izquierdo: cuenta atrás de 10 segundos.\nClic derecho: cancelarla."
    L.TIP_CONVERT      = "Solo el líder del grupo."
    L.TIP_PINGS        = "Haz clic para cambiar quién puede usar avisos. Solo el líder."
    L.TIP_DRAG         = "Arrastra esta barra para mover el panel."
    L.TIP_LOCKED       = "Posición bloqueada (desbloquéala en las opciones)."
    L.TIP_OPTIONS      = "Clic derecho: opciones."

    L.NO_TARGET        = "Primero necesitas un objetivo."
    L.NEED_LEAD        = "Necesitas ser el líder del grupo (o asistente en banda)."
    L.NEED_LEADER      = "Necesitas ser el líder del grupo."
    L.NEED_GROUP       = "Necesitas estar en un grupo."
    L.TOO_MANY         = "Una banda de más de 5 jugadores no puede pasar a grupo."
    L.ROLES_UNAVAILABLE = "El sondeo de roles solo funciona si eres líder de un grupo formado por ti (no en buscador de mazmorras ni mazmorras con seguidores)."
    L.LOCKED           = "Posición bloqueada."
    L.UNLOCKED         = "Posición desbloqueada: arrastra la barra del título para mover el panel."
    L.RESET_DONE       = "Ajustes restablecidos."
    L.COMBAT_BLOCKED   = "No puedes hacer eso en combate."
    L.HELP             = "Comandos: /bpp (opciones), /bpp lock, /bpp show, /bpp reset"

    L.OPT_SUBTITLE     = "Un panel de grupo limpio y movible que sustituye al de Blizzard."
    L.OPT_LOCK         = "Bloquear posición"
    L.OPT_ALWAYS_SHOW  = "Mostrar siempre (también sin grupo)"
    L.OPT_HIDE_BLIZZ   = "Ocultar el panel original de Blizzard"
    L.OPT_SIZE         = "Tamaño"
    L.OPT_RESET        = "Restablecer todo"
    L.OPT_GUIDE_HEADER = "Cómo se usa"
    L.OPT_GUIDE        = "- Arrastra la barra del título del panel para moverlo.\n" ..
                         "- El botón \"-\" de la barra lo pliega/despliega.\n" ..
                         "- Clic derecho en la barra del título abre estas opciones.\n" ..
                         "- Pasa el ratón por encima de cualquier botón para ver qué hace.\n" ..
                         "- ¿No estás en grupo? Marca \"Mostrar siempre\" para colocarlo.\n\n" ..
                         "Nota: el panel no se puede mover ni cambiar de tamaño en combate (restricción de Blizzard)."
end

ns.L = L
