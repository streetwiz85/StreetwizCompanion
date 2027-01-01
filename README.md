# Streetwiz Companion

A small, read-only World of Warcraft Forever addon for local dashboards. It records the current character's reputation standings, active quest IDs, objective labels, counts, completion flags and raid lockouts. It runs without a minimap button or extra libraries.

## Installation

1. Download the source from GitHub using **Code → Download ZIP** and extract it.
2. Rename the extracted folder to `StreetwizCompanion`. Place it in `_forever_/Interface/AddOns/`. The folder must directly contain `StreetwizCompanion.toc` and `StreetwizCompanion.lua`.
3. Restart the game, enable Streetwiz Companion and log in. Open the reputation and quest panels and expand groups if there are missing entries.
4. Type `/swcomp` to see the last counts in your chat window. A dash means no valid snapshot was captured for that section.
5. Type `/reload` or log out to save the snapshot. Refresh your local dashboard after WoW has written its files.

## Daten und Datenschutz

Das Addon erfasst Ruf, aktive Quest-IDs, Zieltexte, Zähler und gemeldeten Abgabestatus je Charakter. Mit `/swcomp` siehst du die zuletzt erfassten Anzahlen. Erst nach `/reload` oder dem Ausloggen kann ein lokales Dashboard die neue Datei lesen. Bei fehlenden Einträgen die Gruppen im Ruf- und Questfenster aufklappen und erneut speichern.

WoW speichert die Daten im persönlichen WTF-Ordner. Diese Datei enthält auch eine Charakterkennung. Bitte keine gespeicherten Spielstände auf GitHub hochladen.

Bei einem Update im laufenden Spiel lädt das erste `/reload` den neuen Code. Mit `/swcomp` prüfen und noch einmal `/reload` eingeben, um die neuen Daten zu speichern.

## Raid lockouts · 0.3

Open the Raid Info window and run `/swcomp`. Wait a few seconds for the server response, then use `/reload` to save. The command displays the previous snapshot while requesting a new one. A dash means no valid snapshot yet. Unreported encounters have unknown status. No lockout identifier, names of raid members or loot reservations are collected.

Nach dem Update im laufenden Spiel einmal `/reload` eingeben. Raid-Info öffnen, `/swcomp` eingeben, einige Sekunden auf die Serverantwort warten und erneut `/reload` ausführen. Erfasst werden lokal der Raidname, der Resetzeitpunkt, der gemeldete Fortschritt und verfügbare Bossnamen mit Killstatus. Ein fehlender Eintrag belegt keine freie ID.

## Snapshot format

The game serializes `StreetwizCompanionDB` into the character's SavedVariables folder. Schema 2 retains the schema 1 fields and adds optional maps. It has the following fields.

| Field | Meaning |
| --- | --- |
| `schema`, `guid` | Format version and character GUID for matching a local profile |
| `reps`, `repCount`, `repTime` | Map from `f<id>` to absolute standing, number of factions, server timestamp in seconds |
| `active`, `questCount`, `questTime` | Map from `q<id>` to true, number of active quests, server timestamp in seconds |
| `raidTime`, `raidCount` | Server timestamp and number of locked raids from the last successful response |
| `raidLog` | `rN` holds name/reset timestamp/encounter count/progress. Optional `rNbM` holds 1 or 0 and the boss name separated by a slash |
| `states` | `q<id>` to 1 ready, 0 incomplete or -1 failed. Missing means unknown. |
| `objectives` | `q<id>o<index>` to `current/required/finished/type/label`. Split only at the first four slashes. Missing numbers use -1. Finished is 1, 0 or -1 for unknown. |

Both maps belong to the same snapshot as `active`. Objective counts never imply a turn-in. The game may omit individual objectives or their status.
An absent section means data was unavailable. An empty active map with a zero count is a valid observation. Each section keeps its own last successful timestamp. The game can hide individual entries, so a missing faction has no implied rank. The addon leaves the player's UI settings unchanged.

The addon sends no data and performs no gameplay actions. It saves no account credentials, inventory, chat history or quest descriptions. No external dashboard is required to run it.

## Compatibility

Targets WoW Forever interface 16001. Initial preview. In-game verification is pending.
