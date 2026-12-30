# Streetwiz Companion

A small, read-only World of Warcraft Forever addon for local dashboards. It records the current character's reputation standings and active quest IDs. It runs without a minimap button or extra libraries.

## Installation

1. Download the source from GitHub using **Code → Download ZIP** and extract it.
2. Rename the extracted folder to `StreetwizCompanion`. Place it in `_forever_/Interface/AddOns/`. The folder must directly contain `StreetwizCompanion.toc` and `StreetwizCompanion.lua`.
3. Restart the game, enable Streetwiz Companion and log in. Open the reputation and quest panels and expand groups if there are missing entries.
4. Type `/swcomp` to see the last counts in your chat window. A dash means no valid snapshot was captured for that section.
5. Type `/reload` or log out to save the snapshot. Refresh your local dashboard after WoW has written its files.

## Daten und Datenschutz

Das Addon erfasst den Ruf und die IDs der aktiven Quests je Charakter. Mit `/swcomp` siehst du die zuletzt erfassten Anzahlen. Erst nach `/reload` oder dem Ausloggen kann ein lokales Dashboard die neue Datei lesen. Bei fehlenden Einträgen die Gruppen im Ruf- und Questfenster aufklappen und erneut speichern.

WoW speichert die Daten im persönlichen WTF-Ordner. Diese Datei enthält auch eine Charakterkennung. Bitte keine gespeicherten Spielstände auf GitHub hochladen.

## Snapshot format

The game serializes `StreetwizCompanionDB` into the character's SavedVariables folder. Schema 1 has the following fields.

| Field | Meaning |
| --- | --- |
| `schema`, `guid` | Format version and character GUID for matching a local profile |
| `reps`, `repCount`, `repTime` | Map from `f<id>` to absolute standing, number of factions, server timestamp in seconds |
| `active`, `questCount`, `questTime` | Map from `q<id>` to true, number of active quests, server timestamp in seconds |

An absent section means data was unavailable. An empty active map with a zero count is a valid observation. Each section keeps its own last successful timestamp. The game can hide individual entries, so a missing faction has no implied rank. The addon leaves the player's UI settings unchanged.

The addon sends no data and performs no gameplay actions. It saves no account credentials, inventory, chat history or quest text. No external dashboard is required to run it.

## Compatibility

Targets WoW Forever interface 16001. Initial preview. In-game verification is pending.
