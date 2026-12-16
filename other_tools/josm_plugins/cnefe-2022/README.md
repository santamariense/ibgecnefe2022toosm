# CNEFE 2022 JOSM Plugin

A [JOSM](https://josm.openstreetmap.de/) plugin designed to assist
OpenStreetMap contributors in mapping, validating, merging, organizing
and resolving address conflicts using data adapted from Brazil's **CNEFE
2022 / IBGE** (*Cadastro Nacional de Endereços para Fins Estatísticos*).

> **Disclaimer:** This tool is an independent community project and is
> neither created nor maintained by IBGE. Data structures and workflows
> are adapted specifically for OpenStreetMap editing.

------------------------------------------------------------------------

## Overview

Everything lives in the **CNEFE 2022** menu in JOSM's top menu bar. The
main tools are also registered as buttons in the JOSM toolbar (yellow
buttons, placed right after *Undo/Redo*). Actions that depend on the
selection stay disabled until a valid selection is made.

| Menu entry | Shortcut | Purpose |
|---|---|---|
| Ligar/Desligar plugin | — | Turn the plugin's tools on or off |
| Resolver IBGE:COD_UNICO_ENDERECO duplicado |  | Resolve overlapping CNEFE IDs between two objects |
| Mesclar preservando ID mais antigo |  | Merge two standalone nodes keeping the oldest OSM ID |
| Organizador de nomes | — | Reorganize name tags of streets |
| Organizador de múltiplos CEPs por via | — | Manage several postal codes per street |
| Destacar selecionados automaticamente | — | Toggle auto-highlight of the selection |
| Baixar dados do Overpass... | — | Download a municipality's data from Overpass |
| Copiar name=* da camada de fundo | — | Click-to-copy street names from a background layer |
| Configurações do Plugin CNEFE 2022... | — | Plugin settings |
| Links e Ferramentas Web | — | Quick links to the CNEFE web tools |
| Filtro Mostrar Apenas | — | Preset JOSM filters |
| Sobre o plugin CNEFE 2022 para OpenStreetMap | — | About dialog |

Actions without a default shortcut can be bound in
**Edit > Preferences > Shortcuts** (search for "CNEFE").

------------------------------------------------------------------------

## Features

### 1. JOSM Validator Tests

The plugin registers two automated validation suites in JOSM's built-in
Validator:

-   **POI & Address Proximity Validation (`CnefeValidatorTest`)**
    -   **Rule 101 --- Duplicate `IBGE:COD_UNICO_ENDERECO` (Optional):**
        Flags objects sharing overlapping CNEFE unique address
        identifiers (supporting semicolon-separated values and numeric
        ranges like `100-105`). Disabled by default, as shared CNEFE
        codes across distinct units/entrances may be intentional
        depending on local mapping conventions.
    -   **Rule 102 --- Similar Names within Threshold (`<30m`
        default):** Detects nearby objects with matching or similar
        normalized `name` tokens (ignoring common Brazilian business
        stop words such as *Ltda, ME, EPP, Comércio, Serviços*).
    -   **Rule 103 --- Proximity & Shared Classification Tags (`<30m`
        default):** Flags nearby objects sharing identical primary tags
        (`addr:housenumber`, `amenity`, `craft`, `office`, `shop`,
        `tourism`, `healthcare`, `place`, or `brand`) when their house
        numbers do not explicitly differ.
    -   *IBGE Pairing Filter (Rules 102 & 103):* Enabled by default so
        warnings trigger only when **exactly one** object in the pair
        carries `IBGE:COD_UNICO_ENDERECO` and the other does
        not---preventing false positives between two already-conflated
        CNEFE points.
    -   **Auto-Fix:** Provides a one-click merge fix that preserves the
        older OSM primitive ID, copies missing tags from the newer
        object, and deletes the duplicate.
-   **Duplicate Place Names Detection (`CnefePlaceValidatorTest` ---
    Rule 7300)**
    -   Scans open data layers for `place=*` nodes and ways with
        identical or fuzzy-matched names (using accent stripping,
        administrative stop-word filtering, and Levenshtein distance)
        within a configurable radius (default: `3000 m`).
    -   Checks `name`, `alt_name`, `old_name`, `official_name`,
        `short_name`, and `loc_name`.
    -   Inspired by the `bairrodup.jar` plugin by *raphaelmirc*.

### 2. Real-Time Place Duplicate Monitor

-   Listens to dataset edits (added primitives, tag changes, moved
    nodes, modified ways) across all active OSM data layers.
-   Displays non-intrusive toast notifications when a newly added or
    edited `place=*` duplicates or closely resembles an existing place
    within the configured radius.

### 3. Editing & Conflict Resolution Tools

-   **Merge Preserving Oldest ID ():**
    -   Merges two selected standalone nodes (not part of any way or
        relation), keeping the oldest OSM ID (or existing server object
        over a newly created one). Ways and relations are not supported.
    -   Opens an interactive conflict resolution table whenever both
        objects have different values for the same tag key, allowing you
        to pick either value, concatenate them (`val1;val2`), or drop
        the tag.
-   **Resolve Duplicate `IBGE:COD_UNICO_ENDERECO` ():**
    -   Compares two selected objects side-by-side when they share
        overlapping CNEFE IDs (available when duplicate IBGE checking is
        enabled in settings).
    -   Allows choosing which object retains the shared identifier(s)
        while preserving each object's exclusive codes and automatically
        compacting consecutive ranges.

### 4. Name Organizer (`CNEFE 2022 > Organizador de nomes`)

Reorganizes name tags of the selected objects in a card-based dialog.

-   **Scope:** streets only. Every selected object must be a `type:way`
    with `highway=*` and `name=*`, and when more than one way is
    selected, all of them must share the same `name`.
-   **Managed tags:** `name`, `alt_name`, `old_name`, `loc_name`,
    `official_name` and `short_name`.
-   Each value is a card. Edit it in place, or **drag it** (by the `⠿`
    handle) to another tag. `name` is mandatory and accepts a single
    value; the other tags accept multiple values.
-   Highlights duplicated values (⚠ *Duplicado*) and an empty `name`.
-   **Selecionar trechos + zoom:** selects only the objects of the same
    type with identical name tags and zooms to them.
-   **Copiar nome para a ferramenta web:** copies the current `name` to
    the clipboard, to be pasted into the CNEFE web tools.
-   *Restaurar* reverts to the original tags; *Aplicar* writes a single
    undoable command.

### 5. Postal Code (CEP) Organizer (`CNEFE 2022 > Organizador de múltiplos CEPs por via`)

A non-modal dialog that writes postal-code tags on the selected
`highway=*` ways. It is enabled when every selected object is a highway
way with the same `name`. **Ler da seleção** reloads the values after you
change the selection (non-highway objects are then ignored). A live
preview shows exactly which tags will be written or updated;
existing unrelated tags are never erased.

-   **Tab 1 --- Geral:** `postal_code`, with several CEPs separated by
    `;` (e.g. `96501-466;96501-332`). Use when the CEP covers the whole
    street, or when unsure where each CEP starts/ends.
-   **Tab 2 --- Par / Ímpar:** `postal_code:side:even` and
    `postal_code:side:odd`. Not affected by reversing the way direction.
    **Sugerir por último dígito** splits CEPs automatically by the last
    digit.
-   **Tab 3 --- Esquerda / Direita:** `postal_code:left` and
    `postal_code:right`, relative to the way direction. Focusing a field
    highlights the corresponding side on the map, and **Inverter Left ↔
    Right** swaps the values.
-   **Combining schemes:** by default only the tags of the active tab
    are written. Check **Permitir combinar múltiplas tags de CEP
    simultaneamente** to write more than one scheme at once.
-   **`source:*` tags:** optionally filled automatically for each
    postal-code tag (default value `CNEFE 2022 / IBGE`).
-   Warns when a CEP does not have 8 digits (it is still saved) and when
    more than one scheme is being combined.
-   Includes a link to the CEP manual
    (`https://cnefe.mapaslivre.com.br/tutoriais/pdf/ceps_manual.pdf`).

### 6. Overpass Download (`CNEFE 2022 > Baixar dados do Overpass...`)

Downloads data for a whole municipality in one step.

-   Choose **Município**, **Estado** (all 27 UFs), **Overpass server**
    (the built-in list plus any server found in JOSM's
    `download.overpass.servers` preference) and **timeout**.
-   Layers/filters (each one optional):
    -   `type:node place=*` --- place points (neighborhoods, etc.);
    -   `type:way highway=*` --- roads;
    -   `IBGE:COD_UNICO_ENDERECO=*` --- CNEFE addresses/POIs.
-   The municipality boundary relation (`admin_level=8`) is always
    included.
-   The generated Overpass QL query is shown and **can be edited by
    hand** before downloading.
-   Optionally **merges into the active data layer** instead of
    creating a new one.
-   The last used values are remembered between sessions.

### 7. Selection Highlight (`CNEFE 2022 > Destacar selecionados automaticamente`)

A toggle (menu item and toolbar button, **off each time JOSM starts**).
While it is on and something is selected, it automatically activates the map paint style
*"CNEFE - Destaca selecionados, esmaece os demais"*, which highlights the
selected objects and fades everything else, and zooms to the selection;
the style is deactivated again when the selection is cleared.

The plugin also installs its bundled `.mapcss` styles in JOSM's map
paint preferences (initially **disabled**), so they can be enabled from
the Map Paint panel when needed. It also adds JOSM's **Coloured
Streets** style to that list, inactive, if it is not there yet.

### 8. Copy `name=*` from Background Layer (`CNEFE 2022 > Copiar name=* da camada de fundo`)

A toggle mode (menu item and toolbar button) for quickly reusing street
names from a background layer, such as the CNEFE MVT layer or another
vector/data layer.

-   With the mode on, the cursor becomes a crosshair with a hint.
-   **Left-click** near a street (within ~14 px) while **nothing is
    selected** in the active data layer: the `name` of the nearest
    `highway=*` is copied to the clipboard and a notification shows the
    copied value (or tells you that no named street was found there).
-   Paste it into the `name` field of the way you are editing.

### 9. CNEFE MVT Imagery Layer

The plugin can add/update an imagery layer named **CNEFE 2022 / IBGE**
(vector tiles, `mvt[25]`) using the OSM account logged in to JOSM.

-   A token is requested from the CNEFE web service and the layer URL is
    updated automatically (`z={z}` is converted to `z={zoom}`).
-   Runs at JOSM startup when **auto-sync is enabled** (default), or on
    demand with **Sincronizar agora** in the settings.
-   It also syncs when the CNEFE layer is added and no check has been
    made yet in the session.
-   Access to the MVT layer requires approval. If it is not granted, a
    notification explains why (for example, asking you to contribute in
    the *Logradouros* tool to unlock it).
-   The account is detected from JOSM's authentication (OAuth 1.0a,
    OAuth 2.0 or basic auth). If it cannot be confirmed, check
    **Manage accounts** or **Edit > Preferences (F12) > OSM Connection**.
-   Leaving the URL blank (or **Limpar / Remover**) removes the layer.

### 10. Preset Filters (`CNEFE 2022 > Filtro Mostrar Apenas`)

Ready-to-use filters for JOSM's Filter panel, installed automatically:

-   Estradas e pontos de lugares
-   Estradas
-   Lugares
-   Estradas sem nome
-   Endereços e POIs para conflação
-   Pontos de Interesse (POIs)

Enable one from the submenu, or use
**Desativar todos os filtros (mostrar todos os dados)** to show
everything again.

### 11. Integrated Web Tools Menu (`CNEFE 2022 > Links e Ferramentas Web`)

Quick-launch menu with direct access to:

-   **Portal CNEFE:** homepage and user panel (*Dividir para
    conquistar* tasking manager);
-   **Ferramentas de Mapa:** Logradouros (with *Faces de Logradouros*),
    Bairros, CEPs, and Nominatim QA (*Nomes de Ruas Incompatíveis*);
-   **Tabelas e Padronizações:** normalization dictionary, POIs, project
    explanation;
-   **Gerenciamento:** statistics and management;
-   **Documentação:** the GitHub repository;
-   **Extras:** *Dicas Rápidas de JOSM*.

Map links automatically append the current JOSM viewport zoom and center
coordinates (`#map=zoom/lat/lon`).

### 12. Automatic Updates

On startup (when enabled) the plugin checks the plugin server in the
background and downloads a new `cnefe.jar` if it differs from the
installed one. The update is applied the next time JOSM starts, and a
notification asks you to restart JOSM. You can also trigger it with
**Verificar agora** in the settings.

### 13. Turn the Plugin On or Off (`CNEFE 2022 > Ligar/Desligar plugin`)

A highlighted checkbox in the menu. Turning it off disables the other
menu entries (including the settings and About), removes the CNEFE
toolbar buttons and preset filters, and switches off the toggle modes.
Turning it on restores them and syncs the MVT token again (if auto-sync
is enabled). The choice is remembered between sessions. The Validator
tests and the real-time place monitor are not controlled by this switch.

### 14. Preferences Backup

As a safety net, the plugin copies JOSM's `preferences.xml` inside the
preferences folder:

-   `preferences_antes_cnefe.xml`: created once, the first time a version
    with this feature runs.
-   `preferences_ultimo_cnefe.xml`: overwritten at every JOSM startup.

### 15. About (`CNEFE 2022 > Sobre o plugin CNEFE 2022 para OpenStreetMap`)

Shows the plugin version and credits, with a link to report problems and
suggestions on
[GitHub Issues](https://github.com/santamariense/ibgecnefe2022toosm/issues/new?labels=josm%20plugin%20cnefe).

------------------------------------------------------------------------

## Configuration

Open **CNEFE 2022 \> Configurações do Plugin CNEFE 2022...** in JOSM's top menu
bar to customize:

| Setting | Preference Key | Default | Description |
|---|---|---|---|
| **POI Proximity Radius** | `plugins.cnefe.distance.threshold` | `30` m | Maximum distance (0--1000 m) for Rules 102 and 103. |
| **Place Duplicate Radius** | `plugins.cnefe.places.far_meters` | `3000` m | Search radius (100--100,000 m) for duplicate/similar `place=*` names. |
| **Real-Time Place Alerts** | `plugins.cnefe.places.live` | `true` | Enables live notifications while editing places. |
| **Require Single IBGE Tag** | `plugins.cnefe.require.ibge.102.103` | `true` | Restricts Rules 102 & 103 to pairs where only one object has `IBGE:COD_UNICO_ENDERECO`. |
| **Check Duplicate IBGE IDs** | `plugins.cnefe.check.duplicate.ibge` | `false` | Enables Rule 101 and the CNEFE ID conflict resolution dialog. Switched off again at every JOSM startup. |
| **MVT layer URL** | `plugins.cnefe.mvt.url` | *(empty)* | URL of the CNEFE 2022 / IBGE vector tile layer; filled automatically by the token sync. |
| **Auto-sync MVT token** | `plugins.cnefe.mvt.auto_sync` | `true` | Syncs the token and updates the MVT layer when JOSM starts. |
| **Auto-update plugin** | `plugins.cnefe.auto.update` | `true` | Checks for and downloads new plugin versions when JOSM starts. |

The settings dialog also lets you:

-   **Choose the toolbar buttons** to display, one checkbox per action
    (all enabled by default; saved in
    `plugins.cnefe.toolbar.enabled.ids`).
-   **Restaurar configurações iniciais:** reset the settings above and the
    toolbar buttons to their defaults and turn the plugin on.

Other preferences remembered by the plugin: `cnefe.plugin.enabled`
(plugin on/off, default `true`) and the `cnefe.overpass.*` keys (last
municipality, state, server, timeout, selected layers and merge option).

------------------------------------------------------------------------

## Building from Source

Requires Java (JDK 11+), Apache Ant, and a local copy of
`josm-custom.jar` (or standard JOSM plugin build environment).

The compiled plugin will be generated at `dist/cnefe.jar`.

### Credits & References

-   **Author:** santamariense
-   **Version:** 1.0.0
-   **Acknowledgments:** Similar place/neighborhood name detection
    inspired by `bairrodup.jar` (raphaelmirc).

------------------------------------------------------------------------

## Compiling and Installing the CNEFE 2022 JOSM Plugin

Because JOSM can be installed in different locations or run with custom
user data directories depending on the operating system and setup,
follow the steps below to build the plugin and place it in the active
JOSM plugins folder.

### 1. Compile the Plugin

Open a terminal in the project root directory (where `build.xml` is
located) and run:

``` bash
ant clean dist
```

If your build needs to point explicitly to a local JOSM `.jar` file
(such as `josm-custom.jar`), pass it via `-Djosm.jar=...`:

``` bash
ant clean dist -Djosm.jar=/path/to/josm-custom.jar
```

-   **Verification:** Confirm that `dist/cnefe.jar` is generated and has
    a current timestamp (for example, `ls -lh dist/cnefe.jar`).

### 2. Install in JOSM

JOSM loads local plugins from the `plugins` subdirectory inside the
**JOSM user data/configuration directory**, not from the application
installation folder.

#### Standard User Directory (Linux / macOS / Windows)

-   **Linux / macOS:**

``` bash
mkdir -p ~/.josm/plugins
cp dist/cnefe.jar ~/.josm/plugins/
```

-   **Windows (PowerShell):**

``` powershell
New-Item -ItemType Directory -Force -Path "$env:APPDATA\JOSM\plugins"
Copy-Item ".\dist\cnefe.jar" -Destination "$env:APPDATA\JOSM\plugins\"
```

#### Custom User Data Directory or Portable Setup

If you or another contributor use a custom profile directory (via
`--userdata=/path/to/dir` or `JOSM_HOME`) or are unsure where JOSM
stores its files:

1.  Open JOSM and go to **Edit \> Preferences** (`F12`) to check the
    active configuration/data and plugin directories shown in the
    preferences/folders dialog.
2.  Copy `dist/cnefe.jar` into the `plugins` subfolder of that active
    directory.

#### Enable and Verify

1.  Close JOSM before copying `dist/cnefe.jar` (or restart JOSM after
    copying).
2.  Open JOSM, go to **Edit \> Preferences** (`F12`) **\> Plugins**,
    check **CNEFE 2022**, click **OK**, and restart JOSM if prompted.
3.  **Verification:** Confirm that the **CNEFE 2022** menu appears in
    JOSM's top menu bar and that **CNEFE 2022** validation rules appear
    in the **Validator** panel.

------------------------------------------------------------------------

# CNEFE 2022 JOSM Plugin Installers

This guide explains how to download and install the **CNEFE 2022**
plugin in **JOSM** on Linux, macOS, and Windows. Once installed, the
plugin can keep itself up to date (see *Automatic Updates* above).

## Installer files

Download the installer for your operating system from the [`installers/`
folder in this GitHub repository](installers/).

| File | Operating system |
|---|---|
| `linux_installer.sh` | Linux |
| `macos_installer.sh` | macOS |
| `windows_installer.bat` | Windows |

## What the installers do

1.  **Download the plugin:** Download the `.jar` file from the [plugin
    server](https://raw.githubusercontent.com/santamariense/ibgecnefe2022toosm/refs/heads/main/other_tools/josm_plugins/cnefe-2022/dist/cnefe.jar).
    The installer keeps the filename provided by the server. If
    unavailable, it uses `cnefe2022.jar`.
2.  **Find JOSM plugin folders:** Search for JOSM `plugins` folders
    while ignoring nested plugin folders (such as `plugins/opendata` and
    `plugins/Mapillary`) and source/build directories.
3.  **Choose installation folders:**
    -   If one clear plugin folder is found, the installer suggests
        using it.
    -   If multiple folders are found, or none can be identified, the
        installer lists existing `.jar` files and offers to copy the
        plugin to all candidate folders.
4.  **Confirm installation:** Review the listed `.jar` files and enter
    `s` to confirm. Files with the same name in the destination folders
    will be overwritten.

## Linux

**Requirements:** Bash 4.0+ and `curl`.

1.  Download `installers/linux_installer.sh`.

2.  Open a terminal and go to the directory where you saved the file.
    For example:

    ``` bash
    cd ~/Downloads
    ```

3.  Make the script executable and run it:

    ``` bash
    chmod +x linux_installer.sh
    ./linux_installer.sh
    ```

4.  Review the plugin folders and `.jar` files. Enter `s` to confirm the
    installation.

## macOS

**Requirements:** macOS Terminal. `curl` is included with macOS.

1.  Download `installers/macos_installer.sh`.

2.  Open Terminal and go to the directory where you saved the file. For
    example:

    ``` bash
    cd ~/Downloads
    ```

3.  Make the script executable and run it:

    ``` bash
    chmod +x macos_installer.sh
    ./macos_installer.sh
    ```

4.  If macOS asks for folder access, allow Terminal to access the
    required folders. Review the files and enter `s` to confirm.

## Windows

**Requirements:** Windows with PowerShell available.

1.  Download `installers/windows_installer.bat`.
2.  Open your Downloads folder (or the folder where you saved the file).
3.  Double-click `windows_installer.bat`. You can also run it from
    Command Prompt or PowerShell.
4.  Review the folders and `.jar` files shown in the window. Enter `s`
    to confirm and wait for the installation to finish.

## Enable the plugin in JOSM

After installation:

1.  Close JOSM and reopen it if it was already running.
2.  Open **Edit → Preferences** (or press **F12**).
3.  Select **Plugins**.
4.  Find and enable/update **CNEFE 2022**.
5.  Apply the changes and restart JOSM if prompted.
