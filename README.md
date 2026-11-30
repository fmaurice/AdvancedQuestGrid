<p align="center"><img src="media/logo-400.png" width="160" alt="Advanced Quest Grid logo"></p>

# Advanced Quest Grid

Every quest of **WoW Forever** in one sortable, filterable grid, with your character's progress.
Data comes from [QuestieDB](https://github.com/Questie/QuestieDB), the database behind Questie.

> Not affiliated with the Questie team. Advanced Quest Grid only reads QuestieDB's public API.

## Features

- **All quests in a grid**: ID, name, zone, type, level, required level, XP, faction, status.
- **Status for your character**, updated live as you accept and turn in quests:

  | Status | Meaning |
  |---|---|
  | Available | Level reached and prerequisites done |
  | Locked | Level too low, or a previous quest is missing |
  | In progress | In your quest log |
  | Completed | Already turned in by this character |
  | Impossible | Other faction/class, above max level, or an exclusive quest was chosen |

- **XP at your level**: the classic XP reduction is applied when you outlevel a quest.
  Type another level in the *Level* box to plan ahead.
- **Filters on every column**:
  - global search (name, NPCs, zone, objective, ID; several words = AND, `-word` excludes);
  - name text filter, min/max for levels and XP;
  - checkbox filters for **zone** (with search), **type**, **faction** and **status**,
    each with *Show all* / *Hide all*.
- **Sorting**: click a header, click again to reverse, **Shift+click** to add a secondary sort.
- **Details on hover**: objective, quest giver, turn-in NPC, prerequisites (green = done), XP.
- Quest, NPC and zone names are shown in your game language (QuestieDB translations).
  The addon's own interface is in English and French.
- Filters, sorting and window position are saved.

## Usage

- Minimap button (drag it around the minimap), the addon compartment menu, or `/aqg`
  (also `/questgrid`). Escape closes the window.
- `/aqg minimap` hides or shows the minimap button.

## Requirements

- **QuestieDB** (required). It ships with Questie 12; install Questie or QuestieDB on its own.
- Questie is optional. When present, its LibDBIcon library is used for the minimap button.

## Known limitations

- Profession and reputation requirements are not taken into account in the status.
- Holiday quests show as *Available* outside of their event.
- The reduced XP is an approximation of the Classic rule (rounded to 5).

## Contributing

Bug reports and translations are welcome. UI strings live in `Locales.lua`
(enUS by default, frFR as an example override).

## License

MIT. See [LICENSE](LICENSE).
