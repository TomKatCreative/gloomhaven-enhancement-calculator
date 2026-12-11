# Database Schema Reference

> **Files**: `lib/data/database_helper.dart`, `lib/data/database_backup_service.dart`, `lib/data/database_migrations.dart`

This document provides a comprehensive reference for the SQLite database schema, migrations, and key operations.

## Overview

- **Database Name**: `GloomhavenCompanion.db`
- **Current Schema Version**: 21
- **ORM**: sqflite (direct SQL)
- **Pattern**: Singleton DatabaseHelper

> **Conditional schema**: When `kTownSheetEnabled` is `true`, Campaigns and Parties tables plus `PartyId` column on Characters are created on fresh installs.

## Tables

### MetaData

Tracks database version and app info for migration management.

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| `DatabaseVersion` | INTEGER | NOT NULL | Current schema version |
| `AppVersion` | TEXT | NOT NULL | App version string (e.g., "4.3.0") |
| `AppBuildNumber` | INTEGER | NOT NULL | Build number |
| `LastUpdated` | DATETIME | | Timestamp of last migration |

**Added in**: v8

---

### Characters

Core character data storage.

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| `CharacterId` | INTEGER | PRIMARY KEY AUTOINCREMENT | Legacy ID (backward compat) |
| `CharacterUUID` | TEXT | NOT NULL | UUID primary identifier |
| `CharacterName` | TEXT | NOT NULL | Display name |
| `CharacterClassCode` | TEXT | NOT NULL | Class code (e.g., "br") |
| `PreviousRetirements` | INTEGER | NOT NULL | Retirement count |
| `CharacterXp` | INTEGER | NOT NULL | Experience points |
| `CharacterGold` | INTEGER | NOT NULL | Gold amount |
| `CharacterNotes` | TEXT | NOT NULL | User notes |
| `CharacterCheckMarks` | INTEGER | NOT NULL | Check marks (0-18, every 3 = 1 perk) |
| `IsRetired` | BOOL | NOT NULL | Retirement status |
| `ShowResources` | BOOL | NOT NULL (DEFAULT 1) | Whether the Resources section is shown (added v20; defaults on for existing characters) |
| `IsJawsOfTheLion` | BOOL | NOT NULL (DEFAULT 0) | Whether the character was created under the JotL edition (added v20; hides PQ/resources even for non-JotL classes) |
| `Variant` | TEXT | NOT NULL | Class variant name |

**Frosthaven Resources** (added v7):

| Column | Type | Default | Description |
|--------|------|---------|-------------|
| `ResourceHide` | INTEGER | 0 | Hides |
| `ResourceMetal` | INTEGER | 0 | Metal |
| `ResourceLumber` | INTEGER | 0 | Lumber |
| `ResourceArrowvine` | INTEGER | 0 | Arrowvine herb |
| `ResourceAxenut` | INTEGER | 0 | Axenut herb |
| `ResourceRockroot` | INTEGER | 0 | Rockroot herb |
| `ResourceFlamefruit` | INTEGER | 0 | Flamefruit herb |
| `ResourceCorpsecap` | INTEGER | 0 | Corpsecap herb |
| `ResourceSnowthistle` | INTEGER | 0 | Snowthistle herb |

**Personal Quest Fields** (added v18):

| Column | Type | Default | Description |
|--------|------|---------|-------------|
| `PersonalQuestId` | TEXT | `''` | FK to PersonalQuestsTable._id (e.g., "pq_gh_510") |
| `PersonalQuestProgress` | TEXT | `'[]'` | JSON array of ints (progress per requirement) |

**Party Fields** (added v18):

| Column | Type | Default | Description |
|--------|------|---------|-------------|
| `PartyId` | TEXT | NULL | FK to Parties._id (nullable — unassigned characters have NULL) |

---

### ~~Perks~~ (Removed in v19)

> **Dropped in v19.** Perk definitions are now loaded directly from `PerksRepository.getPerksForCharacter()` at runtime. The table existed in v5-v18 for storing seeded perk definitions. Migration code (v5-v17) still references this table for users upgrading from old versions.

**Perk ID Format** (still used by `CharacterPerks` and `PerksRepository`):
```
{classCode}_{variant}_{paddedNumber}{letter}
```
- `paddedNumber`: Derived from the perk's explicit `number` field (1-based, zero-padded: 01, 02, ..., 15). This is a stable identity number declared on each `Perk(N, ...)` definition, not the list position.
- `letter`: a, b, c... for multiple copies (quantity > 1)

Examples:
- `br_base_01a` - Brute, base variant, perk 1, first copy
- `br_base_01b` - Brute, base variant, perk 1, second copy
- `dh_frosthavenCrossover_05a` - Doomstalker crossover variant

---

### CharacterPerks

Join table linking characters to their perk selections.

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| `AssociatedCharacterUuid` | TEXT | NOT NULL | FK to Characters.CharacterUUID |
| `AssociatedPerkId` | TEXT | NOT NULL | Perk ID (format: `{classCode}_{variant}_{paddedNumber}{letter}`, where `paddedNumber` is 1-based from the perk's explicit `number` field) |
| `CharacterPerkIsSelected` | BOOL | NOT NULL | Selection state |

**Auto-created**: When a character is inserted, rows are created for all matching perks (IDs from `PerksRepository.getPerkIds()`) with `isSelected = 0`.

---

### ~~Masteries~~ (Removed in v19)

> **Dropped in v19.** Mastery definitions are now loaded directly from `MasteriesRepository.getMasteriesForCharacter()` at runtime. The table existed in v7-v18 for storing seeded mastery definitions.

---

### CharacterMasteries

Join table linking characters to their mastery achievements.

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| `AssociatedCharacterUuid` | TEXT | NOT NULL | FK to Characters.CharacterUUID |
| `AssociatedMasteryId` | TEXT | NOT NULL | Mastery ID (format: `{classCode}_{variant}_{number}`, where `number` is 0-based from the mastery's explicit `number` field) |
| `CharacterMasteryAchieved` | BOOL | NOT NULL | Achievement state |

**Conditional creation**: Only created when `character.shouldShowMasteries == true` (the class/variant has masteries in `MasteriesRepository`).

**Reconciliation**: `DatabaseMigrations.reconcileCharacterRows` makes every character's `CharacterPerks`/`CharacterMasteries` rows exactly one per ID the app shows for its class and variant. It runs as the v21 step and at the end of every restore.

---

### ~~PersonalQuestsTable~~ (Removed in v19)

> **Dropped in v19.** Personal quest definitions are now loaded directly from `PersonalQuestsRepository` at runtime. The table existed in v18 for storing seeded quest definitions (id, number, title, edition). Requirements, unlock class, and unlock envelope were always stored in the repository, not the DB.

**Added in**: v18 | **Removed in**: v19

---

> **Gated by** `kTownSheetEnabled` — these tables only exist when the feature flag is enabled.

### Campaigns

Tracks game campaigns with edition-specific prosperity.

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| `_id` | TEXT | PRIMARY KEY | UUID |
| `Name` | TEXT | NOT NULL | Campaign name |
| `Edition` | TEXT | NOT NULL | GameEdition.name (e.g., "gloomhaven") |
| `ProsperityCheckmarks` | INTEGER | NOT NULL DEFAULT 0 | Raw checkmark count |
| `DonatedGold` | INTEGER | NOT NULL DEFAULT 0 | Sanctuary donations |
| `CreatedAt` | DATETIME | | Creation timestamp |

**Added in**: v19 (conditional)

---

### Parties

Tracks parties within a campaign.

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| `_id` | TEXT | PRIMARY KEY | UUID |
| `CampaignId` | TEXT | NOT NULL | FK to Campaigns._id |
| `Name` | TEXT | NOT NULL | Party name |
| `Reputation` | INTEGER | NOT NULL DEFAULT 0 | Party reputation (-20 to +20) |
| `CreatedAt` | DATETIME | | Creation timestamp |
| `Location` | TEXT | DEFAULT '' | Current scenario location |
| `Notes` | TEXT | DEFAULT '' | Party notes |
| `Achievements` | TEXT | DEFAULT '[]' | JSON array of achievement strings |

**Foreign Key**: `CampaignId REFERENCES Campaigns(_id) ON DELETE CASCADE`

**Added in**: v19 (conditional)

---

## Key Operations

### Character Operations

| Method | Description |
|--------|-------------|
| `insertCharacter(Character)` | Create character + auto-populate perks/masteries |
| `updateCharacter(Character)` | Update character core data |
| `deleteCharacter(Character)` | Cascading delete (char + perks + masteries) |
| `queryAllCharacters()` | Fetch all characters |

### Perk Operations

| Method | Description |
|--------|-------------|
| `queryCharacterPerks(String uuid)` | Fetch perk selections for character |
| `updateCharacterPerk(CharacterPerk, bool)` | Update selection state |

> Perk definitions are loaded via `PerksRepository.getPerksForCharacter()` (not from DB).

### Mastery Operations

| Method | Description |
|--------|-------------|
| `queryCharacterMasteries(String uuid)` | Fetch mastery achievements |
| `updateCharacterMastery(CharacterMastery, bool)` | Update achievement state |

> Mastery definitions are loaded via `MasteriesRepository.getMasteriesForCharacter()` (not from DB).

### Personal Quest Operations

> Quest definitions are loaded via `PersonalQuestsRepository` (not from DB).
> Characters store their assigned quest ID and progress directly in the Characters table.

### Campaign Operations

| Method | Description |
|--------|-------------|
| `queryAllCampaigns()` | Fetch all campaigns |
| `insertCampaign(Campaign)` | Create a new campaign |
| `updateCampaign(Campaign)` | Update campaign data (name, prosperity, etc.) |
| `deleteCampaign(String campaignId)` | Cascading delete (campaign + parties + unlink characters) |

### Party Operations

| Method | Description |
|--------|-------------|
| `queryParties(String campaignId)` | Fetch parties for a campaign |
| `insertParty(Party)` | Create a new party |
| `updateParty(Party)` | Update party data |
| `deleteParty(String partyId)` | Delete party and unlink characters |

### Character-Party Linking

| Method | Description |
|--------|-------------|
| `assignCharacterToParty(String uuid, String? partyId)` | Link/unlink a character to a party |
| `queryCharactersByParty(String partyId)` | Fetch characters in a party |

### Backup Operations (`DatabaseBackupService`)

Accessed via `DatabaseHelper.instance.backupService`.

| Method | Description |
|--------|-------------|
| `generateBackup()` | Export all tables + SharedPrefs as JSON string |
| `restoreBackup(String)` | Validate the whole backup (throws `BackupException` with nothing changed), then replace all tables except MetaData and reconcile perk/mastery rows in one transaction, and apply prefs after it commits |

---

## Migration History

### Overview

| Version | Key Changes |
|---------|-------------|
| v1–v4 | App 3.0.0–3.2.1. Integer `_id` characters, `CharacterPerks.CharacterID`, uppercase class codes (`'BR'`, never rewritten). Upgrades only regenerated the Perks table |
| v5 | UUID migration, perk table regeneration |
| v6 | Perk cleanup, add Ruinmaw class |
| v7 | Frosthaven perks, masteries table, resources |
| v8 | MetaData table, Variant column, TEXT IDs |
| v9 | Add Vimthreader class |
| v10 | Add CORE class |
| v11 | Add DOME class |
| v12 | Add Skitterclaw class |
| v13 | Add GH2E classes (Bruiser, Tinkerer, etc.) |
| v14 | Add Mercenary Pack 2025 classes |
| v15 | Fix consume_X icon references |
| v16 | Add Alchemancer class |
| v17 | Rename item_minus_one icon |
| v18 | Personal Quests table (24 GH quests), PQ columns on Characters |
| v19 | Drop all definition tables (Perks, Masteries, PersonalQuests) — loaded from repositories |
| v20 | Add `ShowResources` (toggles Resources section, default shown) and `IsJawsOfTheLion` (persists JotL edition choice, default 0) flags to Characters |
| v21 | No schema change. Reconcile perk/mastery rows with each character's class and variant: backfill pre-v7 masteries (BUG-001), delete hidden 4.0.x mastery rows (BUG-002) |

### Critical Migrations

#### v5: UUID Migration

Rebuilds Characters and CharacterPerks around a text `Uuid` (`migrateToUuids`).

**Process**:
1. Rebuild CharacterPerks with `CharacterUuid` copied from the old integer `CharacterID`
2. Rebuild Characters, dropping the v1–v4 `ClassColor`/`ClassIcon`/`ClassRace`/`ClassName` columns
3. Set each existing character's `Uuid` to its integer `_id` as text (`'1'`, `'2'`, …) — no UUIDs are generated; only characters created from v5 on get real UUIDs

#### v7: Frosthaven Support

Adds masteries system and resource tracking.

**New Tables**:
- `Masteries` - Mastery definitions
- `CharacterMasteries` - Join table

**New Columns** (Characters):
- 9 resource columns with DEFAULT 0

#### v8: Variant System

Major schema overhaul for multi-edition class support.

**Changes**:
1. Create `MetaData` table for version tracking
2. Add `Variant` column to Characters (default: "base")
3. Convert perk/mastery IDs from INT to TEXT
4. Regenerate perks/masteries with new ID format

**New Perk ID Format**:
```
{classCode}_{variant}_{paddedIndex}{letter}
```

#### Infuser Perk Fix (v8)

The legacy (4.0.0) Infuser list defined perk 9 as a single check instead of two, so its last two legacy rows are shifted: legacy **724 is perk 10** and **725 is perk 11**, and perk 9's second check had no legacy row. The v8 step inserts `infuser_base_11a` from 725's selection, moves 724's selection to 725 (→ `infuser_base_10a`), and clears 724 (→ `infuser_base_09b`, unselected). Proven for all four 724/725 combinations by `test/migration/legacy_id_mapping_test.dart`.

---

### Opening the Database

`DatabaseHelper._open` is the only place the database is opened.

- **Copy before upgrade:** if the file on disk is older than the app's schema, `_copyBeforeUpgrade` first copies it to `GloomhavenCompanion.db.v<old>.bak` next to it (`DatabaseHelper.preUpgradeCopyPath`). A failed upgrade rolls back anyway; the copy is for an upgrade that succeeds but changes data wrongly, so a later version can recover it. One copy per version upgraded from. If the copy fails, the upgrade still runs. Fresh installs, same-version opens and downgrades make no copy.
- **Upgrade:** `_onUpgrade` runs every step from `oldVersion` in one transaction, then stamps MetaData. Any failure rolls back everything, so the file stays at its old version and the next launch retries.
- **Legacy repairs (`preSteps`):** some old data breaks a shipped step, so a repair runs just before that step, in the same transaction:
  - before v6→v7, `dropLateV6DevTables` drops the mastery tables that late-v6 dev builds created (RISK-003);
  - before v7→v8, `repairLegacyRows` deletes perk/mastery rows with no character and adds the missing Infuser 725 row (BUG-003). By then every database has the v7 layout, so one repair covers v1–v7.
- **Downgrade:** a file from a newer app version is refused with `DatabaseTooNewException` (in `lib/data/database_too_new_exception.dart`). It is never deleted, so updating the app gets the data back (RISK-001).
- **Failure screen:** if the open throws for any reason, `Home` shows `DatabaseOpenErrorView` in place of the Characters page. It offers **Export database** (shares the raw `.db` file from `DatabaseHelper.databasePath()`) and **Contact developer** (`sendSupportEmail` with the error attached).

---

## Perk & Mastery Definitions (Repository-Based)

As of v19, perk and mastery definitions are loaded directly from code repositories at runtime — no database tables needed.

### Loading Definitions

```dart
// In CharactersModel._loadPerks():
character.perks = PerksRepository.getPerksForCharacter(classCode, variant);

// In CharactersModel._loadMasteries():
character.masteries = MasteriesRepository.getMasteriesForCharacter(classCode, variant);
```

### Creating CharacterPerk/Mastery Records

When a character is inserted, `DatabaseHelper.insertCharacter()` creates join records using IDs from the repositories:

```dart
final perkIds = PerksRepository.getPerkIds(classCode, variant);
for (final perkId in perkIds) {
  INSERT INTO CharacterPerks VALUES (characterUuid, perkId, 0);
}
```

### Historical Context

The Perks and Masteries **definition tables** existed in v5-v18. They were seeded from the same repositories and regenerated whenever a new class was added (migrations v9-v17). Removing them eliminates redundant data and the need for regeneration migrations when adding classes or fixing perk text.

The **CharacterPerks** and **CharacterMasteries** join tables (which store user progress) remain unchanged.

---

## Helper Functions

### indexToLetter

Converts a 0-based index to a lowercase letter (defined in `perks_repository.dart`):

```dart
String indexToLetter(int index) => String.fromCharCode('a'.codeUnitAt(0) + index);
// 0 → 'a', 1 → 'b', ..., 25 → 'z'
```

Used for generating unique perk IDs when quantity > 1.

---

## Backup Format

The backup is a 3-element JSON array: `[tableNames, tableData, sharedPrefs]`.

```json
[
  ["Characters", "CharacterPerks", "CharacterMasteries", "MetaData"],
  [
    [
      {"CharacterUUID": "uuid-string", "CharacterName": "Bob", "CharacterClassCode": "br", "...": "..."}
    ],
    [
      {"AssociatedCharacterUuid": "uuid-string", "AssociatedPerkId": "br_base_01a", "CharacterPerkIsSelected": 1}
    ],
    [
      {"AssociatedCharacterUuid": "uuid-string", "AssociatedMasteryId": "bn_base_0", "CharacterMasteryAchieved": 0}
    ],
    [
      {"DatabaseVersion": 19, "AppVersion": "4.3.0", "AppBuildNumber": 100, "LastUpdated": "2025-01-15T10:30:00.000"}
    ]
  ],
  {
    "settings": {"darkTheme": true, "useDefaultFonts": false},
    "calculator": {"selectedEdition": 0},
    "town": {},
    "enhancerLevels": {},
    "classUnlocks": {}
  }
]
```

- Element 0: Table names (parallel with element 1)
- Element 1: Array of row arrays, one per table
- Element 2: SharedPreferences export (added in later versions; may be absent in older backups)

**Note**: All definition tables (Perks, Masteries, PersonalQuests) were removed in v19 and were never included in backup. Campaigns and Parties tables ARE included in backup (when `kTownSheetEnabled`) since they contain user-created data.

**Minimum supported backup version**: DB schema v8 (app v4.2.0). Backups from older versions are rejected during restore with a descriptive error message. Backups with no MetaData table (it arrived in v8) get the same message, naming the app as older than 4.2.0.

**Restore is all-or-nothing.** The JSON shape, MetaData version, each character's class and variant, and the settings are all validated before anything is written. The wipe and inserts run in one transaction, so a failed insert rolls back to the user's data. The `MetaData` table is never cleared or restored, because it describes the running schema, not the backup.

---

## Migration Best Practices

Migrations are tested end to end from every historical schema (v1 onward) by the harness in `test/migration/` and `test/backup/`. **Follow the checklist in [`database_migration_testing.md`](database_migration_testing.md#adding-a-migration)** — the tripwire test fails until the outgoing schema is frozen. Known data bugs the harness found are in [`known_data_bugs.md`](known_data_bugs.md).

In short:

1. **Append only** — never modify a step that has shipped (every push to `dev` ships to the internal track)
2. **Bump** `_databaseVersion` in `database_helper.dart` and append a step to `_runMigrations` (key = the version upgraded *from*)
3. **Match `_createTables`** for fresh installs, and add `??=` defaults in `DatabaseBackupService.restoreBackup` for older backups
4. `_onUpgrade` stamps MetaData via `updateMetaDataTable()` after all steps — steps don't call it themselves
5. **Legacy data fixes go in `preSteps`**, never in a shipped step. When old data breaks a shipped step, add a repair function to `DatabaseMigrations` and register it in `_runMigrations`' `preSteps` map under that step's key
6. Run `flutter test` and the on-device run before release
