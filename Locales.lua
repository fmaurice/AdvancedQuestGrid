local _, ns = ...

-- UI strings. Quest, NPC and zone names already come localized from QuestieDB and the game
-- client; only the addon's own texts live here. enUS is the default, other locales override it.
local L = {
    title = "Advanced Quest Grid",
    search = "Search (name, NPC, zone, objective, ID)",
    myLevel = "Level",
    myLevelTip = "Level used for XP and availability. Empty = your character's level.",
    reset = "Reset",
    hint = "Click a header to sort, Shift+click for a secondary sort. Hover a row for details.",
    count = "%s / %s quests  ·  %s XP",
    loading = "Loading quests…",
    any = "All",
    min = "min", max = "max",
    col = {
        id = "ID", name = "Name", zone = "Zone", type = "Type", level = "Lvl", reqLevel = "Req",
        xp = "XP", faction = "Faction", status = "Status",
    },
    type = { zone = "Zone", class = "Class", profession = "Profession", event = "Event", special = "Special" },
    fac = { A = "Alliance", H = "Horde", B = "Both" },
    showAll = "Show all",
    hideAll = "Hide all",
    none = "None",
    menuSearch = "Search…",
    multiCount = "%d / %d",
    statusNot = { done = "Not completed", locked = "Not locked", na = "Not impossible" },
    status = {
        available = "Available", locked = "Locked", active = "In progress",
        done = "Completed", na = "Impossible",
    },
    statusTip = {
        available = "Level reached and prerequisites done.",
        locked = "Level too low or a previous quest is missing.",
        active = "In your quest log.",
        done = "Already completed by this character.",
        na = "Other faction/class, level too high, or an exclusive quest was chosen.",
    },
    tip = {
        objective = "Objective", giver = "Quest giver", ender = "Turn in", zone = "Zone",
        level = "Level %s (required %s)", xp = "XP: %s (at your level: %s)", prereq = "Requires",
        item = "(starts from an item)", varLevel = "variable",
    },
    unknownZone = "Unknown",
    noQuestieDB = "Advanced Quest Grid: QuestieDB is missing or too old (%s).",
    loaded = "Advanced Quest Grid loaded. Type /aqg to open.",
    minimap = {
        click = "Click: open / close",
        drag = "Drag: move around the minimap",
        hide = "/aqg minimap: hide or show this button",
        hidden = "minimap button hidden (/aqg minimap to show it again)",
        shown = "minimap button shown",
    },
    sorts = {
        [-1] = "Epic", [-21] = "Hallow's End", [-22] = "Seasonal", [-24] = "Herbalism",
        [-25] = "Battlegrounds", [-41] = "Day of the Dead", [-61] = "Warlock", [-81] = "Warrior",
        [-82] = "Shaman", [-101] = "Fishing", [-121] = "Blacksmithing", [-141] = "Paladin",
        [-161] = "Mage", [-162] = "Rogue", [-181] = "Alchemy", [-182] = "Leatherworking",
        [-201] = "Engineering", [-221] = "Treasure Map", [-261] = "Hunter", [-262] = "Priest",
        [-263] = "Druid", [-264] = "Tailoring", [-284] = "Special", [-304] = "Cooking",
        [-324] = "First Aid", [-344] = "Legendary", [-364] = "Darkmoon Faire",
        [-365] = "Ahn'Qiraj War", [-366] = "Lunar Festival", [-367] = "Reputation",
        [-368] = "Invasion", [-369] = "Midsummer", [-370] = "Brewfest", [-374] = "Noblegarden",
        [-375] = "Pilgrim's Bounty", [-376] = "Love is in the Air", [-378] = "Children's Week",
    },
}

local overrides = {}
overrides.frFR = {
    search = "Recherche (nom, PNJ, zone, objectif, ID)",
    myLevel = "Niveau",
    myLevelTip = "Niveau utilisé pour l'XP et la disponibilité. Vide = niveau de votre personnage.",
    reset = "Réinitialiser",
    hint = "Clic sur un en-tête pour trier, Maj+clic pour un tri secondaire. Survolez une ligne pour le détail.",
    count = "%s / %s quêtes  ·  %s XP",
    loading = "Chargement des quêtes…",
    any = "Tous",
    col = {
        id = "ID", name = "Nom", zone = "Zone", type = "Type", level = "Niv", reqLevel = "Req",
        xp = "XP", faction = "Faction", status = "Statut",
    },
    type = { zone = "Zone", class = "Classe", profession = "Métier", event = "Évènement", special = "Spécial" },
    fac = { A = "Alliance", H = "Horde", B = "Les deux" },
    showAll = "Tout afficher",
    hideAll = "Tout masquer",
    none = "Aucun",
    menuSearch = "Rechercher…",
    multiCount = "%d / %d",
    statusNot = { done = "Pas terminées", locked = "Pas bloquées", na = "Pas impossibles" },
    status = {
        available = "Disponible", locked = "Bloquée", active = "En cours",
        done = "Terminée", na = "Impossible",
    },
    statusTip = {
        available = "Niveau atteint et prérequis faits.",
        locked = "Niveau trop bas ou quête précédente manquante.",
        active = "Dans votre journal de quêtes.",
        done = "Déjà terminée par ce personnage.",
        na = "Autre faction/classe, niveau trop haut, ou quête exclusive déjà choisie.",
    },
    tip = {
        objective = "Objectif", giver = "Donneur", ender = "Rendu à", zone = "Zone",
        level = "Niveau %s (requis %s)", xp = "XP : %s (à votre niveau : %s)", prereq = "Nécessite",
        item = "(commence par un objet)", varLevel = "variable",
    },
    unknownZone = "Inconnue",
    noQuestieDB = "Advanced Quest Grid : QuestieDB est absent ou trop ancien (%s).",
    loaded = "Advanced Quest Grid chargé. Tapez /aqg pour l'ouvrir.",
    minimap = {
        click = "Clic : ouvrir / fermer",
        drag = "Glisser : déplacer autour de la minicarte",
        hide = "/aqg minimap : masquer ou afficher ce bouton",
        hidden = "bouton de minicarte masqué (/aqg minimap pour le réafficher)",
        shown = "bouton de minicarte affiché",
    },
    sorts = {
        [-1] = "Épique", [-21] = "Sanssaint", [-22] = "Saisonnier", [-24] = "Herboristerie",
        [-25] = "Champs de bataille", [-41] = "Jour des morts", [-61] = "Démoniste", [-81] = "Guerrier",
        [-82] = "Chaman", [-101] = "Pêche", [-121] = "Forge", [-141] = "Paladin",
        [-161] = "Mage", [-162] = "Voleur", [-181] = "Alchimie", [-182] = "Travail du cuir",
        [-201] = "Ingénierie", [-221] = "Carte au trésor", [-261] = "Chasseur", [-262] = "Prêtre",
        [-263] = "Druide", [-264] = "Couture", [-284] = "Spécial", [-304] = "Cuisine",
        [-324] = "Secourisme", [-344] = "Légendaire", [-364] = "Foire de Sombrelune",
        [-365] = "Guerre d'Ahn'Qiraj", [-366] = "Fête lunaire", [-367] = "Réputation",
        [-368] = "Invasion", [-369] = "Solstice d'été", [-370] = "Fête des Brasseurs",
        [-374] = "Jardin des nobles", [-375] = "Bienfaits du pèlerin",
        [-376] = "De l'amour dans l'air", [-378] = "Semaine des enfants",
    },
}

-- Recursive merge: missing keys fall back to English
local function merge(base, over)
    for k, v in pairs(over) do
        if type(v) == "table" and type(base[k]) == "table" then
            merge(base[k], v)
        else
            base[k] = v
        end
    end
end

local locale = GetLocale and GetLocale() or "enUS"
if overrides[locale] then merge(L, overrides[locale]) end

ns.L = L
