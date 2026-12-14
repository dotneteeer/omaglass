import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../user.dock" as DockUi
import "MenuModel.js" as MenuModel
import "file:/usr/share/omarchy/shell/services" as ShellServices

Item {
  id: root

  // Critically damped spring stepped every frame. Unlike an animation restarted
  // per key press, it keeps its velocity when the target moves again, so a held
  // arrow (40 steps/s) becomes one even motion; a single step settles in ~150 ms.
  component Follower: FrameAnimation {
    property real target: 0
    property real value: 0
    property real velocity: 0
    property real omega: 40
    function snap() { value = target; velocity = 0 }
    running: Math.abs(target - value) > 0.25 || Math.abs(velocity) > 1
    onTriggered: {
      var dt = Math.min(frameTime, 1 / 60)
      // Sub-steps keep the explicit integration stable for stiff springs (pointer: omega 120).
      var n = Math.ceil(dt * omega / 0.5), h = dt / n
      for (var i = 0; i < n; i++) {
        velocity += (-omega * omega * (value - target) - 2 * omega * velocity) * h
        value += velocity * h
      }
      if (Math.abs(target - value) <= 0.25 && Math.abs(velocity) <= 1) snap()
    }
  }

  // Injected by omarchy-shell when this plugin is summoned.
  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var shell: null
  property var manifest: null

  // Plugin lifecycle hooks. The host calls open(payloadJson) after
  // `omarchy-shell shell summon omarchy.menu ...` and close() when hidden.
  property string pendingInitialMenu: "root"

  function open(payloadJson) {
    var payload = ({})
    try { payload = JSON.parse(payloadJson || "{}") } catch (e) { payload = ({}) }

    if (payload.fontFamily) root.fontFamily = payload.fontFamily
    // A shell that started mid-update may never have read the shipped menu
    // whole; reading it again here keeps the menu from opening empty.
    if (root.defaultMenuItems.length === 0) defaultMenuFile.reload()

    if (payload.mode === "keybindings") {
      root.openKeybindings()
    } else if (payload.mode === "select" || payload.mode === "input") {
      root.openDmenu(payload)
    } else {
      root.openRoute(payload.initialMenu || payload.menu || "root")
    }
  }

  function close() {
    root.cancel()
  }

  function refresh() {
    defaultMenuFile.reload()
    userMenuFile.reload()
    languageFile.reload()
    menuCatalogFile.reload()
    root.refreshKeybindings()
    return "ok"
  }

  function ping() { return "ok" }

  property string fontFamily: Style.font.menuFamily
  // JSONC menu definitions. The shell parses both at startup and merges
  // the user file on top of the defaults, so the keybind → IPC → visible
  // path doesn't have to shell out to bash + jq on every open.
  property string defaultMenuPath: omarchyPath + "/default/omarchy/omarchy-menu.jsonc"
  property string userMenuPath: Quickshell.env("HOME") + "/.config/omarchy/extensions/omarchy-menu.jsonc"
  // Display language for the shipped rows. The code lives in
  // ~/.config/omarchy/language (omarchy-language owns it); a missing file
  // means English. The catalog at default/i18n/<code>/menu.json is applied
  // to the default items before the user extension merges on top, so a
  // user's own rows and retitles always win.
  property string language: "en"
  property var menuCatalog: ({})
  readonly property string languagePath: Quickshell.env("OMARCHY_LANGUAGE_FILE") || ((Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/omarchy/language")
  property var defaultMenuItems: []
  property var userMenuItems: []
  // Whether each file has answered once, loaded or (the user's) missing. At
  // startup both arrive separately, and evaluating guards for the first alone
  // would run the whole batch twice; an open before then evaluates anyway.
  property bool defaultMenuSettled: false
  property bool userMenuSettled: false
  property bool isOpen: false
  // What the shell's toggle reads. A dmenu (Super+K) does not count, so a menu shortcut
  // pressed over it opens the menu instead of only closing the dmenu.
  readonly property bool opened: isOpen && !dmenuActive
  property string mode: "menu"
  readonly property bool dmenuActive: mode === "select" || mode === "input" || mode === "keybindings"
  property string dmenuPrompt: ""
  property var dmenuOptions: []
  property string keybindingsRaw: ""
  property var keybindingsEntries: []
  property var keybindingsOptions: []
  property bool keybindingsLoaded: false
  property bool keybindingsRefreshPending: false
  property var displayRows: []
  property bool dmenuMultiple: false
  property var dmenuSelected: []
  // What the last confirmed change applied; a failed change returns the checks here.
  property var dmenuSaved: []
  property string dmenuChangeKey: ""
  property var dmenuOnChange: []
  property string selectionFile: ""
  property string doneFile: ""
  property int dmenuWidth: 300
  property int dmenuMaxHeight: 0
  property bool requestActive: false
  property bool rowsLoaded: false
  property string activeMenu: "root"
  property string filterText: ""
  // Resets of filterText reach the search line; its edits come back through setFilter.
  onFilterTextChanged: if (filterInput.text !== filterText) filterInput.text = filterText
  property int selectedIndex: 0
  property bool cursorActive: false
  // Rows with a `alt:` stand-in show and run it while this holds.
  property bool altHeld: false
  property int requestSerial: 0
  property int applySerial: 0
  property var items: ({})
  property var itemOrder: []
  property var navStack: []
  property var providersLoaded: ({})
  property var providerQueue: []
  property int providerRevision: 0

  // Shared application engine (entries, hidden filters, icons, launch,
  // removal), owned by the shell and also used by the standalone launcher.
  // Omarchy hands cloned menus a null appLibrary, so the Apps list came up empty.
  // Fall back to a local AppLibrary only in that case.
  readonly property var appLibrary: (root.shell && root.shell.appLibrary) || (localAppLibrary.item || null)
  Loader {
    id: localAppLibrary
    active: !!root.shell && !root.shell.appLibrary
    sourceComponent: ShellServices.AppLibrary { }
  }
  // Theme-first icon index (polish-bin/icon-index): upstream's scan skips the
  // symlinked MacTahoe-* trees, so apps fell back to hicolor/Yaru art.
  property var iconIndex: ({})
  property var pendingIconIndex: ({})
  // polish-bin/icon-tiles touches this after drawing tiles for newly installed apps.
  FileView {
    path: Quickshell.env("HOME") + "/.cache/omaglass-icons.stamp"
    watchChanges: true
    onFileChanged: if (!iconScan.running) iconScan.running = true
  }
  Process {
    id: iconScan
    running: true
    command: [Quickshell.env("HOME") + "/.config/omarchy/polish-bin/icon-index"]
    onStarted: root.pendingIconIndex = ({})
    stdout: SplitParser {
      onRead: function(line) {
        var name = line.substring(line.lastIndexOf("/") + 1).replace(/\.(svg|png)$/, "")
        if (name && !root.pendingIconIndex[name]) root.pendingIconIndex[name] = line
      }
    }
    onExited: root.iconIndex = root.pendingIconIndex
  }
  function appIconSource(name) {
    var path = root.iconIndex[String(name || "")]
    return path ? Util.fileUrl(path) : root.appLibrary.iconSource(name)
  }
  property bool deleteConfirmOpen: false
  property var deleteTarget: null
  onIsOpenChanged: if (!isOpen) { deleteConfirmOpen = false; deleteTarget = null }
  // Bound to the central [menu] section in shell.toml via Commons.Color.qml.
  // Each color already includes its alpha companion (composed in the
  // singleton), so consumers can drop them straight into a Rectangle.
  property color background: Commons.Color.menu.background
  property color foreground: Commons.Color.menu.text
  property color border: Commons.Color.menu.border
  property var borderSpec: Border.surfaceSpec("menu", "border", border, Math.max(1, Style.space(2)))
  property color scrim: Commons.Color.menu.scrim
  property color selectedBackground: Commons.Color.menu.selectedBackground
  property color selectedText: Commons.Color.menu.selectedText
  property color selectedBorder: Commons.Color.menu.selectedBorder
  property var selectedBorderSpec: Border.surfaceSpec("menu", "selected-border", selectedBorder, 0)
  readonly property real rowReservedBorderLeft: Border.left(selectedBorderSpec)
  readonly property real rowReservedBorderRight: Border.right(selectedBorderSpec)
  // macOS/Spotlight proportions: a rounder card with a thin inset, rows that
  // nearly reach its edge, and row pills concentric with the card corner.
  readonly property int cardRadius: Style.space(18)
  property int contentMargin: Style.space(8)
  // Vertical space the card spends outside the content column: padding plus the border.
  readonly property real cardChrome: contentMargin * 2 + Border.top(borderSpec) + Border.bottom(borderSpec)
  readonly property int cornerRadius: cardRadius - contentMargin
  property int headerHeight: Style.space(38)
  property int contentSpacing: Style.space(6)
  property int baseRowHeight: Style.space(36)
  property int detailRowHeight: Style.space(48)
  // Room for the "No matches" glyph and line; a single compact row is too short for it.
  property int emptyStateHeight: Style.space(96)
  // How much of the first hidden row stays visible at the fold — enough to
  // read as a cut-off row rather than a bottom border.
  property int rowPeek: Math.round(baseRowHeight * 0.55)
  property int rowSpacing: Style.spacing.xs
  property int dividerHeight: Style.space(17)
  property bool searchDivider: false
  property int layoutSerial: 0
  // Menus whose rows carry long labels get the wide card.
  readonly property var wideMenus: ({ "trigger.capture.screenrecord": true, "appearance.font": true, "update.kernel": true })
  property int cardWidth: Math.min(root.dmenuActive ? Style.space(root.dmenuWidth) : (root.wideMenus[root.activeMenu] === true ? Style.space(520) : Style.space(300)), panel.width - Style.gapsOut * 2)
  property int visibleRowsHeight: root.dmenuActive ? dmenuRowListHeight(layoutSerial, filterText) : rowListHeight(layoutSerial, filterText, searchDivider)
  property int cardHeight: root.dmenuActive
    ? Math.min(cardChrome + headerHeight + (mode === "input" ? 0 : contentSpacing + visibleRowsHeight), panel.height - Style.gapsOut * 2)
    : Math.min(Math.max(cardChrome + headerHeight + contentSpacing + visibleRowsHeight, previewActive ? Style.space(380) : 0), panel.height - Style.gapsOut * 2)

  function finishRequest(selection) {
    if (!root.requestActive || !root.doneFile) {
      root.isOpen = false
      return
    }

    var activeSelectionFile = root.selectionFile
    var activeDoneFile = root.doneFile
    root.requestActive = false
    root.selectionFile = ""
    root.doneFile = ""

    if (selection === null || selection === undefined) {
      resultProc.command = ["bash", "-c", ": > " + Util.shellQuote(activeDoneFile)]
    } else {
      resultProc.command = ["bash", "-c", "printf '%s\\n' " + Util.shellQuote(selection) + " > " + Util.shellQuote(activeSelectionFile) + "; : > " + Util.shellQuote(activeDoneFile)]
    }
    resultProc.running = true
  }

  function runAction(action) {
    var command = String(action || "")
    if (!command) return

    var summon = MenuModel.summonAction(command)
    if (summon) {
      if (summon.id === "omarchy.menu") {
        root.open(summon.payload)
        return
      }
      if (root.shell && root.shell.summon(summon.id, summon.payload)) return
    }

    Util.execDetached(command)
  }

  function isSnapshotRow(itemId) {
    var entry = root.item(itemId)
    return !!(entry && entry.snapshotTitle)
  }

  function showsDetail(itemId, detail) {
    return !!detail && (root.filterText || root.dmenuActive || root.isSnapshotRow(itemId))
  }

  function rowHeightForDetail(itemId, detail) {
    return root.showsDetail(itemId, detail) ? root.detailRowHeight : root.baseRowHeight
  }

  // Height the card can devote to rows before running off the screen — or
  // past the frozen top edge once a search has pinned the card in place.
  // Uses panel.cardTop rather than effectiveCardTop: the centered top is
  // derived from the card height, which this value feeds.
  function availableRowsHeight() {
    var top = panel.cardTop >= 0 ? panel.cardTop : Style.gapsOut
    var available = panel.height - top - Style.gapsOut - root.cardChrome - root.headerHeight - root.contentSpacing
    // The starting menu sets the ceiling along with the offset: drilling into
    // a longer submenu scrolls behind the fold instead of growing the card.
    if (panel.maxRowsHeight >= 0) available = Math.min(available, panel.maxRowsHeight)
    // A card that swallows the whole screen reads as a page, not a menu.
    return Math.min(available, Math.round(panel.height * 0.7))
  }

  // When every row fits, the list gets its full height. When they don't,
  // the card must end mid-row: a clipped row is what tells the eye there is
  // more below the fold, so never come out even on a row boundary.
  function foldedListHeight(totals, available) {
    var count = totals.length
    if (count === 0) return root.baseRowHeight
    if (totals[count - 1] <= available) return totals[count - 1]

    var peek = root.rowPeek
    var full = 0
    while (full < count && totals[full] <= available) full++
    while (full > 1 && totals[full - 1] + root.rowSpacing + peek > available) full--
    if (full < 1) return Math.max(available, root.baseRowHeight)

    return totals[full - 1] + root.rowSpacing + peek
  }

  function rowListHeight(_serial, _filter, _divider) {
    var rows = root.displayRows
    if (rows.length === 0) return root.emptyStateHeight

    var totals = []
    var total = 0
    var previousSection = ""

    for (var i = 0; i < rows.length; i++) {
      var row = rows[i]
      if (i > 0) total += root.rowSpacing
      if (row.section && row.section !== previousSection) total += root.dividerHeight
      total += root.rowHeightForDetail(row.itemId, row.detail)
      previousSection = row.section
      totals.push(total)
    }

    return foldedListHeight(totals, availableRowsHeight())
  }

  function dmenuRowListHeight(_serial, _filter) {
    if (root.mode === "input") return 0
    var rows = root.displayRows
    if (rows.length === 0) return root.emptyStateHeight

    var available = availableRowsHeight()
    if (root.dmenuMaxHeight > 0) available = Math.min(available, Style.space(root.dmenuMaxHeight))

    var totals = []
    var total = 0
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) total += root.rowSpacing
      total += root.rowHeightForDetail(rows[i].itemId, rows[i].detail)
      totals.push(total)
    }

    return foldedListHeight(totals, available)
  }

  function item(id) {
    return root.items[id] || null
  }

  // ------------------------------------------------------------------
  // JSONC → normalized item array. Mirrors the bash bin's jq pipeline so
  // the on-disk authoring format stays untouched.
  // ------------------------------------------------------------------

  function stripJsonc(raw) {
    return MenuModel.stripJsonc(raw)
  }

  function normalizeAliases(value) {
    return MenuModel.normalizeAliases(value)
  }

  function normalizeItem(id, raw) {
    return MenuModel.normalizeItem(id, raw)
  }

  function parseMenuJsonc(raw) {
    return MenuModel.parseMenuJsonc(raw)
  }

  function parseCatalog(raw) {
    try {
      var parsed = JSON.parse(raw || "{}")
      return (parsed && typeof parsed === "object" && !Array.isArray(parsed)) ? parsed : ({})
    } catch (e) {
      return ({})
    }
  }

  function setLanguage(raw) {
    var code = String(raw || "").trim()
    if (!/^[a-z]{2,3}(-[A-Za-z]{2})?$/.test(code)) code = "en"
    if (root.language === code) return
    root.language = code
    menuCatalogFile.reload()
    keybindingsPreloadTimer.stop()
    keybindingsRefreshTimer.restart()
  }

  // Merge defaults + user extension. Later entries override earlier ones
  // on a per-key basis (so the user can tweak label/icon/action without
  // re-declaring the whole row).
  // Catalog-only rebuilds pass skipGuards: retitling rows cannot change any
  // when/checked answer, so re-running the guard batch would be pure waste.
  function rebuildItemsFromSources(skipGuards) {
    var translatedDefaults = MenuModel.applyTranslations(root.defaultMenuItems, root.menuCatalog)
    // The root row is injected by the merge (it has no JSONC entry), so its
    // "Go" label comes from the catalog's root entry; the merge only uses
    // it for the injected row, never over a user-supplied heading.
    var rootCatalog = root.menuCatalog.root
    var mergedMenu = MenuModel.mergeMenuSources(translatedDefaults, root.userMenuItems, rootCatalog && rootCatalog.label)
    root.providerRevision += 1
    root.providersLoaded = ({})
    root.providerQueue = []
    root.items = mergedMenu.items
    root.itemOrder = mergedMenu.itemOrder
    root.rowsLoaded = true
    if (!skipGuards && root.defaultMenuSettled && root.userMenuSettled) root.evaluateGuards()
    if (root.isOpen) {
      root.rebuildDisplay()
      if (!root.dmenuActive) {
        if (root.filterText.trim()) root.loadProvidersForSearch()
        else root.loadProviderForMenu(root.activeMenu)
      }
    }
  }

  // Each known provider is a tiny bash one-liner that enumerates a list and
  // emits one tab-delimited row per item: `label\tvalue\tcurrent`. The shell
  // turns those into menu items children of `menuId`. A `volatile` provider
  // re-runs every time its submenu is entered, so a font installed since the
  // shell started shows up without restarting it.
  readonly property var providers: ({
    "fonts": {
      script: "current=$(omarchy-font-current 2>/dev/null); omarchy-font-list 2>/dev/null | while read -r f; do [[ -z $f ]] && continue; printf '%s\\t%s\\t%s\\n' \"$f\" \"$f\" \"$current\"; done",
      icon: "",
      volatile: true,
      actionFor: function(value) { return "omarchy-font-set " + Util.shellQuote(value) }
    },
    "power-profiles": {
      script: "current=$(powerprofilesctl get 2>/dev/null); omarchy-powerprofiles-list 2>/dev/null | while read -r p; do [[ -z $p ]] && continue; printf '%s\\t%s\\t%s\\n' \"$p\" \"$p\" \"$current\"; done",
      icon: "\udb81\udc0b",
      // Profile names are powerprofilesctl ids; only the label is translated,
      // and the id stays searchable through searchTerms.
      labelFor: function(value) {
        if (value === "power-saver") return Commons.I18n.t("menu.powerProfilePowerSaver")
        if (value === "balanced") return Commons.I18n.t("menu.powerProfileBalanced")
        if (value === "performance") return Commons.I18n.t("menu.powerProfilePerformance")
        return value
      },
      actionFor: function(value) { return "omarchy-powerprofiles-set autodetect " + Util.shellQuote(value) }
    },
    // Kernel names are package names, the same in every language.
    "kernels": {
      script: "current=$(omarchy-kernel get 2>/dev/null); omarchy-kernel list 2>/dev/null | while read -r k; do [[ -z $k ]] && continue; printf '%s\\t%s\\t%s\\n' \"$k\" \"$k\" \"$current\"; done",
      icon: "\uf17c",
      volatile: true,
      actionFor: function(value) { return "omarchy-kernel set " + Util.shellQuote(value) }
    },
    // systemd-boot's snapshot entries, newest first, as omarchy-boot-sync
    // published them. Picking one boots it once; it can be restored from there.
    // On Limine, omarchy-snapshot list asks sudo for snapper's table, which a
    // menu has no terminal for.
    "snapshots": {
      script: "[[ $(omarchy-boot-backend) == systemd-boot ]] || exit 0; omarchy-snapshot list 2>/dev/null | while IFS=$'\\t' read -r n title; do [[ -z $n ]] && continue; printf '%s\\t%s\\t\\n' \"$title\" \"$n\"; done",
      icon: "\udb80\udc6f",
      volatile: true,
      actionFor: function(value) { return "omarchy-launch-floating-terminal-with-presentation omarchy-snapshot boot " + Util.shellQuote(value) }
    },
    // Rows carry a fourth field (the English name) so searching "danish"
    // finds the row labeled with its native name; mergeProviderRows turns
    // it into an alias.
    "languages": {
      script: "current=$(omarchy-language 2>/dev/null); omarchy-language list 2>/dev/null | while IFS=$'\\t' read -r name code english; do [[ -z $code ]] && continue; printf '%s\\t%s\\t%s\\t%s\\n' \"$name\" \"$code\" \"$current\" \"$english\"; done",
      icon: "\uf1ab",
      volatile: true,
      actionFor: function(value) { return "omarchy-language " + Util.shellQuote(value) }
    }
  })

  function slugify(value) {
    return MenuModel.slugify(value)
  }

  // The apps provider is QML-native: rows come from the shared AppLibrary
  // (DesktopEntries) instead of a bash enumeration, so they carry image
  // icons, launch feedback, and uninstall support like the launcher.
  function mergeAppRows() {
    if (!root.appLibrary) return

    var rows = root.appLibrary.sortedEntries("")
    var appRows = []
    for (var j = 0; j < rows.length; j++) {
      var entry = rows[j].entry
      var appId = String(entry.id || "")
      if (!appId) continue
      var subtext = root.appLibrary.entrySubtext(entry)
      var aliases = subtext ? [subtext] : []
      try {
        if (entry.keywords && typeof entry.keywords.join === "function") aliases = aliases.concat(entry.keywords)
      } catch (e) { }
      appRows.push({
        id: "apps." + appId,
        parent: "apps",
        kind: "app",
        icon: "",
        appIcon: String(entry.icon || ""),
        appId: appId,
        label: root.appLibrary.entryName(entry),
        title: "",
        target: "",
        description: subtext,
        action: "",
        provider: "",
        aliases: aliases,
        searchTerms: [],
        when: "",
        checked: "",
        disabled: "",
        order: 0
      })
    }

    var merged = MenuModel.mergeAppRows(root.items, root.itemOrder, appRows)
    root.items = merged.items
    root.itemOrder = merged.itemOrder
    if (root.isOpen) root.rebuildDisplay()
  }

  function startProviderForMenu(id) {
    var entry = root.item(id)
    if (!entry || !entry.provider || root.providersLoaded[id]) return
    if (entry.provider === "apps") {
      // appLibrary can still be null right after (re)load; leave it unloaded so
      // onAppLibraryChanged below fills the list instead of it staying empty.
      if (!root.appLibrary) return
      root.providersLoaded[id] = true
      root.mergeAppRows()
      return
    }
    var spec = root.providers[entry.provider]
    if (!spec) return

    root.providersLoaded[id] = true
    providerProc.menuId = id
    providerProc.providerKey = entry.provider
    providerProc.revision = root.providerRevision
    providerProc.collected = ""
    providerProc.command = ["bash", "-lc", spec.script]
    providerProc.running = true
  }

  function mergeProviderRows(rows, menuId, providerKey) {
    var spec = root.providers[providerKey]
    if (!spec) return
    var lines = String(rows || "").split("\n")
    var providerRows = []
    var takenIds = ({})
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i].trim()
      if (!line) continue
      var parts = line.split("\t")
      var rawLabel = parts[0] || ""
      var titleParts = providerKey === "snapshots" ? MenuModel.snapshotTitleParts(rawLabel) : [rawLabel, ""]
      var label = spec.labelFor ? spec.labelFor(titleParts[0]) : titleParts[0]
      var value = parts[1] || parts[0] || ""
      var current = parts[2] || ""
      if (!label) continue
      // Distinct values can slugify alike — Fira Code and Fira-Code both give
      // fira-code — and a repeated id is dropped, which would silently lose a
      // row from the list. Nudge it until it is the row's own.
      var rowId = menuId + "." + root.slugify(value)
      while (takenIds[rowId]) rowId += "-"
      takenIds[rowId] = true

      providerRows.push({
        id: rowId,
        parent: menuId,
        kind: "action",
        icon: (value === current) ? "✓" : (spec.icon || ""),
        label: label,
        title: "",
        target: "",
        description: titleParts[1],
        snapshotTitle: providerKey === "snapshots" ? rawLabel : "",
        action: spec.actionFor(value),
        provider: "",
        aliases: [],
        searchTerms: (parts[3] ? [parts[3]] : []).concat(label !== rawLabel ? [rawLabel] : []),
        when: "",
        checked: "",
        disabled: "",
        order: 0
      })
    }
    var merged = MenuModel.swapProviderRows(root.items, root.itemOrder, menuId, providerRows)
    root.items = merged.items
    root.itemOrder = merged.itemOrder
    if (root.isOpen) root.rebuildDisplay()
  }

  function startNextProvider() {
    if (providerProc.running) return

    while (root.providerQueue.length > 0) {
      var id = root.providerQueue.shift()
      var entry = root.item(id)
      if (!entry || !entry.provider || root.providersLoaded[id]) continue

      root.startProviderForMenu(id)
      return
    }
  }

  // Entering a submenu is the one moment a volatile list is worth paying for
  // again: it may have been reshaped by the last pick from it. Search doesn't
  // invalidate, or every keystroke would restart the same enumeration.
  function invalidateVolatileProvider(id) {
    var entry = root.item(id)
    var spec = entry && entry.provider ? root.providers[entry.provider] : null
    if (spec && spec.volatile) root.providersLoaded[id] = false
  }

  function loadProviderForMenu(id) {
    var entry = root.item(id)
    if (!entry || !entry.provider || root.providersLoaded[id]) return

    // Native providers don't touch providerProc, so they never need to queue.
    if (entry.provider === "apps") {
      root.startProviderForMenu(id)
      return
    }

    if (providerProc.running) {
      if (root.providerQueue.indexOf(id) < 0) root.providerQueue = root.providerQueue.concat([id])
      return
    }

    root.startProviderForMenu(id)
  }

  function loadProvidersForSearch() {
    var active = root.item(root.activeMenu) ? root.activeMenu : "root"

    for (var i = 0; i < root.itemOrder.length; i++) {
      var entry = root.item(root.itemOrder[i])
      if (!entry || !entry.provider || root.providersLoaded[entry.id]) continue
      if (active !== "root" && entry.id !== active && !root.isDescendantOf(entry.id, active)) continue
      // A submenu its guard hides has no rows to search.
      if (!root.isVisible(entry)) continue

      root.loadProviderForMenu(entry.id)
    }
  }

  function depthFor(id) {
    return MenuModel.depthFor(root.items, id)
  }

  function pathFor(id) {
    return MenuModel.pathFor(root.items, id)
  }

  function parentPathFor(id) {
    return MenuModel.parentPathFor(root.items, id)
  }

  function isDescendantOf(id, ancestorId) {
    return MenuModel.isDescendantOf(root.items, id, ancestorId)
  }

  function childCount(id) {
    return MenuModel.childCount(root.items, root.itemOrder, id)
  }

  // Guarded items are hidden when their `when:` evaluates false. Static
  // submenus are also hidden when none of their descendants are visible;
  // provider-backed menus stay visible because their rows load on demand.
  function isVisible(entry) {
    return MenuModel.isVisible(root.items, root.itemOrder, root.whenResults, entry)
  }

  // Label with the ✓ marker baked in when `checked:` or `disabled:` evaluated
  // truthy.
  function labelFor(entry) {
    return MenuModel.labelFor(entry, root.checkedResults, root.disabledResults)
  }

  // Typed on a Russian layout: map Cyrillic to the QWERTY key at the same position.
  function latinQuery(value) {
    var ru = "йцукенгшщзхъфывапролджэячсмитьбюё"
    var en = "qwertyuiop[]asdfghjkl;'zxcvbnm,.`"
    var out = ""
    for (var i = 0; i < value.length; i++) {
      var c = value[i], lc = c.toLowerCase(), k = ru.indexOf(lc)
      out += k < 0 ? c : (c === lc ? en[k] : en[k].toUpperCase())
    }
    return out
  }

  function searchableToken(value) {
    return MenuModel.searchableToken(value)
  }

  function leafIdFor(id) {
    return MenuModel.leafIdFor(id)
  }

  function nameSearchText(entry) {
    return MenuModel.nameSearchText(entry)
  }

  function termInSearchWords(term, text) {
    return MenuModel.termInSearchWords(term, text)
  }

  function descriptionTextMatches(query, text) {
    return MenuModel.descriptionTextMatches(query, text)
  }

  // Rows whose `disabled:` evaluated truthy stay listed but dimmed, and the
  // cursor steps over them.
  function isDisabled(entry) {
    return MenuModel.isDisabled(root.disabledResults, entry)
  }

  // A disabled row earns its place in the submenu it belongs to, where the
  // list around it is the point. Search is a list of what you can do, so it
  // leaves them out.
  function matchesQuery(entry, query) {
    return MenuModel.matchesQuery(entry, query, root.isVisible(entry) && !root.isDisabled(entry))
  }

  function searchScore(entry, query) {
    return MenuModel.searchScore(root.items, entry, query)
  }

  function displayRow(entry, detail, score, section) {
    return MenuModel.displayRow(root.items, root.itemOrder, root.checkedResults, root.disabledResults, entry, detail, score, section)
  }

  function rowSelectable(index) {
    if (index < 0 || index >= displayModel.count) return false
    return !displayModel.get(index).disabled
  }

  // First selectable row at or past `from`, continuing in the direction of
  // travel and wrapping. -1 when every row is disabled, which leaves the menu
  // with no cursor at all rather than one parked on a row Enter won't run.
  function nextSelectable(from, direction) {
    var count = displayModel.count
    if (count === 0) return -1

    var step = direction < 0 ? -1 : 1
    var index = ((from % count) + count) % count
    for (var i = 0; i < count; i++) {
      if (root.rowSelectable(index)) return index
      index = (index + step + count) % count
    }

    return -1
  }

  // Park the cursor on a selectable row after the rows underneath it changed.
  // A menu with nothing selectable in it -- every app in it already installed
  // -- shows no cursor at all, and grows one the moment a row can take it.
  function settleCursor() {
    var target = root.nextSelectable(root.selectedIndex, 1)
    root.selectedIndex = target >= 0 ? target : 0
    root.cursorActive = target >= 0
  }

  function rebuildDmenuDisplay() {
    root.snapHighlight()
    displayModel.clear()
    root.searchDivider = false

    if (root.mode === "input") {
      root.displayRows = []
      layoutSerial += 1
      return
    }

    var rows = []
    if (root.dmenuMultiple && root.dmenuOnChange.length === 0) {
      rows.push({
        itemId: "dmenu.apply", disabled: false, kind: "dmenu", icon: "", iconFont: "",
        appIcon: "", appId: "", label: Commons.I18n.t("common.apply"), target: "",
        detail: Commons.I18n.tn("menu.selectedCount", root.dmenuSelected.length).arg(Commons.I18n.formatNumber(root.dmenuSelected.length)), path: "", childCount: 0,
        action: "", provider: "", score: -1, section: ""
      })
    }
    var typed = root.filterText.trim().toLowerCase()
    var query = root.latinQuery(typed)
    for (var i = 0; i < root.dmenuOptions.length; i++) {
      // An option is "<label>", "<glyph>\t<label>", or
      // "<glyph>\t<label>\t<subtext>". The glyph never comes back with the
      // selection; the subtext renders under the label, filters alongside it,
      // and returns with the selection as a stable key for same-named rows.
      var parts = String(root.dmenuOptions[i] || "").split("\t")
      var icon = parts.length > 1 ? parts.shift() : ""
      var label = parts.shift() || ""
      var detail = parts.join("\t")
      var hay = label.toLowerCase() + "\t" + detail.toLowerCase()
      if (query && hay.indexOf(query) < 0 && hay.indexOf(typed) < 0) continue
      rows.push({
        itemId: "dmenu." + i,
        disabled: false,
        kind: "dmenu",
        icon: root.dmenuMultiple ? (root.dmenuSelected.indexOf(MenuModel.dmenuValue(root.dmenuOptions[i])) !== -1 ? "✓" : "○") : icon,
        iconFont: "",
        appIcon: "",
        appId: "",
        label: label,
        target: "",
        detail: detail,
        path: "",
        childCount: 0,
        action: "",
        provider: "",
        score: i,
        section: ""
      })
    }

    root.displayRows = rows
    if (rows.length > 0) displayModel.append(rows)
    layoutSerial += 1

    if (displayModel.count === 0) selectedIndex = 0
    else if (selectedIndex >= displayModel.count) selectedIndex = displayModel.count - 1
    else if (selectedIndex < 0) selectedIndex = 0

    Qt.callLater(function() {
      if (displayModel.count > 0) root.revealCursor()
    })
  }

  function updateDmenuChecks() {
    for (var i = 0; i < displayModel.count; i++) {
      var row = displayModel.get(i)
      if (row.itemId === "dmenu.apply") {
        displayModel.setProperty(i, "detail", Commons.I18n.tn("menu.selectedCount", root.dmenuSelected.length).arg(Commons.I18n.formatNumber(root.dmenuSelected.length)))
      } else if (row.kind === "dmenu") {
        var value = MenuModel.dmenuValue(root.dmenuOptions[Number(row.itemId.substring(6))])
        displayModel.setProperty(i, "icon", root.dmenuSelected.indexOf(value) !== -1 ? "✓" : "○")
      }
    }
  }

  function rebuildDisplay() {
    if (root.dmenuActive) {
      root.rebuildDmenuDisplay()
      return
    }

    if (!root.rowsLoaded) {
      displayModel.clear()
      return
    }

    var active = root.item(root.activeMenu) ? root.activeMenu : "root"
    root.activeMenu = active
    var rows = []
    // The text as typed and its QWERTY twin: «ашдуы» finds Files, «рикз» finds РИКЗ.
    var typedQuery = root.filterText.trim()
    var query = root.latinQuery(typedQuery)
    root.searchDivider = false

    if (query) {
      var currentRows = []
      var drilldownRows = []

      for (var i = 0; i < root.itemOrder.length; i++) {
        var entry = root.item(root.itemOrder[i])
        if (!entry || entry.id === "root") continue
        if (!root.isDescendantOf(entry.id, active)) continue
        var hit = root.matchesQuery(entry, query) ? query
          : (typedQuery !== query && root.matchesQuery(entry, typedQuery) ? typedQuery : "")
        if (!hit) continue

        var detail = root.isSnapshotRow(entry.id) && entry.description ? entry.description : root.parentPathFor(entry.id)
        var row = root.displayRow(entry, detail, root.searchScore(entry, hit))
        if (entry.parent === active) currentRows.push(row)
        else drilldownRows.push(row)
      }

      var searchSort = function(a, b) {
        if (a.score !== b.score) return a.score - b.score
        return a.path.localeCompare(b.path)
      }

      currentRows.sort(searchSort)
      drilldownRows.sort(searchSort)
      root.searchDivider = currentRows.length > 0 && drilldownRows.length > 0
      if (root.searchDivider) {
        for (var d = 0; d < drilldownRows.length; d++) drilldownRows[d].section = "drilldown"
      }
      rows = currentRows.concat(drilldownRows)

      if (active === "root" && root.fileQuery) {
        var fileRows = root.fileRowsFor(root.filterText.trim())
        if (rows.length > 0) for (var f = 0; f < fileRows.length; f++) fileRows[f].section = "files"
        rows = rows.concat(fileRows)
      }
    } else {
      // A Alt stand-in shows in place of its row, never beside it.
      var altVariants = MenuModel.altVariantIds(root.items, root.itemOrder)
      for (var j = 0; j < root.itemOrder.length; j++) {
        var child = root.item(root.itemOrder[j])
        if (!child || child.parent !== active) continue
        if (altVariants[child.id]) continue
        if (!root.isVisible(child)) continue
        rows.push(root.displayRow(child, child.description, child.order))
      }

      // DesktopEntries can reorder its values when an application starts.
      // Keep the Apps menu alphabetical independently of provider refreshes.
      if (active === "apps") {
        rows.sort(function(a, b) {
          var aLabel = String(a.label || "").toLowerCase()
          var bLabel = String(b.label || "").toLowerCase()
          if (aLabel < bLabel) return -1
          if (aLabel > bLabel) return 1
          var aId = String(a.itemId || "")
          var bId = String(b.itemId || "")
          if (aId < bId) return -1
          if (aId > bId) return 1
          return 0
        })
      }
    }

    // Nothing matched yet but fd hasn't answered this text: keep the previous rows
    // instead of flashing the empty state for a frame.
    if (query && rows.length === 0 && root.fileQuery && root.fileAnswered !== root.fileQuery && displayModel.count > 0) return

    root.snapHighlight()
    displayModel.clear()
    root.displayRows = rows
    if (rows.length > 0) displayModel.append(rows)
    layoutSerial += 1

    root.settleCursor()

    Qt.callLater(function() {
      if (displayModel.count > 0) root.revealCursor()
    })
  }

  // Contain alone parks the cursor row flush with the viewport edge, hiding
  // the neighbor entirely and losing the fold affordance. Keep the next
  // hidden row peeking past the cursor in the direction of travel.
  function revealCursor(animated) {
    if (displayModel.count === 0) return
    var fromY = resultList.contentY
    resultList.positionViewAtIndex(root.selectedIndex, ListView.Contain)

    var item = resultList.itemAtIndex(root.selectedIndex)
    if (item) {
      var reach = root.rowPeek + root.rowSpacing
      if (root.selectedIndex < displayModel.count - 1) {
        var maxY = Math.max(resultList.originY, resultList.originY + resultList.contentHeight - resultList.height)
        var overhang = item.y + item.height + reach - (resultList.contentY + resultList.height)
        if (overhang > 0) resultList.contentY = Math.min(resultList.contentY + overhang, maxY)
      }
      if (root.selectedIndex > 0) {
        var underhang = resultList.contentY - (item.y - reach)
        if (underhang > 0) resultList.contentY = Math.max(resultList.contentY - underhang, resultList.originY)
      }
    }

    // Hand the scroll to the follower so the list glides with the pill.
    var toY = resultList.contentY
    resultList.contentY = fromY
    if (!animated || Math.abs(scrollFollower.value - fromY) > 0.5) {
      // Wheel or a rebuild moved the list behind the follower's back: start from here.
      scrollFollower.target = fromY
      scrollFollower.snap()
    }
    scrollFollower.following = !!animated
    scrollFollower.target = toY
    if (!animated) { scrollFollower.snap(); resultList.contentY = toY }
  }

  property real springOmega: 40

  // The list scrolls with the same spring as the pill (see Follower).
  Follower {
    id: scrollFollower
    omega: root.springOmega
    property bool following: false
    onValueChanged: if (following) resultList.contentY = value
  }

  function select(delta) {
    if (displayModel.count === 0) return

    root.disarmPointer()
    var from = cursorActive ? selectedIndex + delta : (delta < 0 ? displayModel.count - 1 : 0)
    var target = root.nextSelectable(from, delta)
    if (target < 0) return
    // Wrapping around glides back across the list too, on a softer spring so the
    // long trip reads as a sweep rather than a jump (~260 ms instead of ~150 ms).
    var far = cursorActive && Math.abs(target - selectedIndex) > Math.abs(delta)
    root.springOmega = far ? 24 : 40
    if (!cursorActive) root.snapHighlight()
    else root.endHighlightSnap()
    cursorActive = true
    selectedIndex = target
    revealCursor(true)
  }

  function setFilter(nextFilter) {
    panel.freezeCardTop()
    root.snapHighlight()
    root.filterText = nextFilter
    root.selectedIndex = 0
    root.cursorActive = root.mode !== "input"
    root.disarmPointer()
    if (!root.dmenuActive && root.filterText.trim()) root.loadProvidersForSearch()
    root.queueFileSearch()
    root.rebuildDisplay()
  }

  function setActiveMenu(id, pushHistory, fromPointer) {
    panel.freezeCardTop()
    root.snapHighlight()
    if (!root.item(id)) id = "root"
    if (pushHistory && id !== root.activeMenu) root.navStack = root.navStack.concat([root.activeMenu])
    var moved = id !== root.activeMenu
    root.activeMenu = id
    root.filterText = ""
    root.selectedIndex = 0
    root.cursorActive = true
    if (fromPointer) pointerGate.allowInitialSample()
    else root.disarmPointer()
    root.rebuildDisplay()
    if (moved) root.playNav(pushHistory ? 1 : -1)
    // A pointer that jumps onto a row and clicks in one event gets no hover on
    // the new row under it, so select that row from the click's own point.
    if (fromPointer && fromPointer.x !== undefined) root.selectUnderPointer(fromPointer)
    root.invalidateVolatileProvider(id)
    root.loadProviderForMenu(id)
  }

  // Submenus slide in like a pushed page: from the right going in, from the left going back.
  function playNav(direction) {
    navAnim.stop()
    navShift.x = direction * Style.space(28)
    listPane.opacity = 0
    navAnim.start()
  }
  ParallelAnimation {
    id: navAnim
    NumberAnimation { target: navShift; property: "x"; to: 0; duration: Style.duration(260); easing.type: Easing.OutCubic }
    NumberAnimation { target: listPane; property: "opacity"; to: 1; duration: Style.duration(200); easing.type: Easing.OutCubic }
  }

  function goBack() {
    if (root.activeMenu === "root") return false

    if (root.navStack.length > 0) {
      var previous = root.navStack[root.navStack.length - 1]
      root.navStack = root.navStack.slice(0, root.navStack.length - 1)
      root.setActiveMenu(previous, false)
      return true
    }

    var active = root.item(root.activeMenu)
    root.setActiveMenu((active && active.parent) ? active.parent : "root", false)
    return true
  }

  function activateIndex(index, fromPointer) {
    if (root.deleteConfirmOpen) return
    if (root.dmenuActive) {
      if (root.mode === "input") {
        root.applyDmenuSelection(root.filterText)
        return
      }
      if (index < 0 || index >= displayModel.count) return
      var picked = displayModel.get(index)
      if (root.mode === "keybindings") {
        var kbEntry = root.keybindingsEntries[Number(picked.itemId.substring(6))]
        applySerial = requestSerial
        isOpen = false  // user: our clone keeps the open state in isOpen
        filterText = ""
        if (kbEntry && kbEntry.dispatcher)
          Util.execArgv(["omarchy-menu-keybindings", "--dispatch", kbEntry.dispatcher, kbEntry.arg])
        return
      }
      if (root.dmenuMultiple) {
        if (picked.itemId === "dmenu.apply") {
          root.applyDmenuSelection(JSON.stringify(MenuModel.dmenuSelections(root.dmenuOptions, root.dmenuSelected)))
        } else {
          var value = MenuModel.dmenuValue(root.dmenuOptions[Number(picked.itemId.substring(6))])
          var selected = MenuModel.toggleDmenuSelection(selectionProc.requestedSelection(), value)
          if (root.dmenuOnChange.length > 0) {
            selectionProc.enqueue(selected)
          } else {
            root.dmenuSelected = selected
            root.updateDmenuChecks()
          }
        }
      } else {
        root.applyDmenuSelection(picked.detail ? picked.label + "\t" + picked.detail : picked.label)
      }
      return
    }

    if (!root.rowSelectable(index)) return

    var row = displayModel.get(index)
    if (row.kind === "menu" || row.kind === "link") {
      root.setActiveMenu(row.target || row.itemId, true, fromPointer)
    } else if (row.kind === "app") {
      var appId = row.appId
      var label = row.label
      applySerial = requestSerial
      isOpen = false
      filterText = ""
      if (root.appLibrary) root.appLibrary.launch(appId, label)
      // user: with the scratchpad open, an app already running elsewhere comes into it too.
      Quickshell.execDetached([Quickshell.env("HOME") + "/.config/omarchy/polish-bin/launch-to-special", appId])
    } else if (row.kind === "file") {
      var filePath = row.target
      applySerial = requestSerial
      isOpen = false
      filterText = ""
      Util.execArgv(["xdg-open", filePath])
    } else {
      var variant = root.altHeld ? root.altVariantFor(row.itemId) : null
      if (variant) root.applySelected(variant.id, variant.action)
      else root.applySelected(row.itemId, row.action)
    }
  }

  function altVariantFor(id) {
    return MenuModel.altVariant(root.items, root.whenResults, root.disabledResults, root.item(id))
  }

  function requestDeleteSelected() {
    if (!root.cursorActive || root.selectedIndex < 0 || root.selectedIndex >= displayModel.count) return
    var row = displayModel.get(root.selectedIndex)
    if (!row || row.kind !== "app") return
    root.deleteTarget = { appId: row.appId, label: row.label, icon: row.appIcon }
    deleteConfirm.selectedIndex = 1
    root.deleteConfirmOpen = true
  }

  function cancelDelete() {
    root.deleteConfirmOpen = false
    root.deleteTarget = null
    deleteConfirm.selectedIndex = 1
    root.disarmPointer()
    Qt.callLater(function() { filterInput.forceActiveFocus() })
  }

  function confirmDelete() {
    var target = root.deleteTarget
    root.deleteConfirmOpen = false
    root.deleteTarget = null
    if (!target) return
    // The menu stays open: the app drops out of the list once it is gone, and
    // only an uninstall that needs a terminal closes it.
    deleteConfirm.selectedIndex = 1
    root.disarmPointer()
    Qt.callLater(function() { filterInput.forceActiveFocus() })
    if (root.appLibrary) root.appLibrary.remove(target.appId, target.label)
  }

  function applyDmenuSelection(value) {
    applySerial = requestSerial
    isOpen = false
    filterText = ""
    root.finishRequest(value)
  }

  function applySelected(id, action) {
    if (!id) { cancel(); return }

    applySerial = requestSerial
    isOpen = false
    filterText = ""
    root.runAction(action)
  }

  function cancel() {
    if (root.dmenuActive) root.finishRequest(null)
    isOpen = false
    filterText = ""
    altHeld = false
  }

  // Super+Space checks this: over a dmenu (Super+K) it switches to the menu, not closes.
  function menuState() { return root.isOpen ? root.mode : "closed" }

  function openExistingMenu(initialMenu) {
    // Replacing a dmenu (Super+K) must answer its caller, or that script waits forever.
    if (root.dmenuActive && root.requestActive) root.finishRequest(null)
    root.snapHighlight()
    altHeld = false
    requestSerial += 1
    mode = "menu"
    requestActive = false
    selectionFile = ""
    doneFile = ""
    activeMenu = root.item(initialMenu) ? initialMenu : "root"
    navStack = []
    filterText = ""
    selectedIndex = 0
    cursorActive = true
    root.disarmPointer()
    root.evaluateGuards()
    isOpen = true
    rebuildDisplay()
    invalidateVolatileProvider(activeMenu)
    loadProviderForMenu(activeMenu)
    // The shell may start before first-install packages have finished placing
    // their icons. Refresh here even when the desktop entry list did not change.
    if (root.appLibrary) root.appLibrary.refreshIcons()
    if (!iconScan.running) iconScan.running = true

    Qt.callLater(function() { filterInput.forceActiveFocus() })
  }

  function openDmenu(payload) {
    root.snapHighlight()
    requestSerial += 1
    mode = payload.mode === "input" ? "input" : "select"
    dmenuPrompt = String(payload.prompt || (mode === "input" ? Commons.I18n.t("menu.inputPrompt") : Commons.I18n.t("menu.selectPrompt")))
    dmenuOptions = Array.isArray(payload.options) ? payload.options : []
    dmenuMultiple = mode === "select" && payload.multiple === true
    dmenuOnChange = dmenuMultiple && Array.isArray(payload.onChange)
      && payload.onChange.every(function(arg) { return typeof arg === "string" }) ? payload.onChange : []
    dmenuChangeKey = String(payload.changeKey || JSON.stringify(dmenuOnChange))
    dmenuSelected = MenuModel.dmenuSelections(dmenuOptions, Array.isArray(payload.selected) ? payload.selected : [], dmenuOnChange.length > 0)
    dmenuSaved = dmenuSelected
    if (dmenuOnChange.length > 0)
      dmenuSelected = MenuModel.dmenuSelections(dmenuOptions, selectionProc.requestedSelection(), true)
    selectionFile = String(payload.selectionFile || "")
    doneFile = String(payload.doneFile || "")
    requestActive = !!doneFile
    dmenuWidth = Math.max(1, Number(payload.width || 300))
    dmenuMaxHeight = Math.max(0, Number(payload.maxHeight || 0))
    activeMenu = "root"
    navStack = []
    filterText = ""
    selectedIndex = 0
    cursorActive = mode !== "input"
    root.disarmPointer()
    isOpen = true
    rebuildDisplay()

    Qt.callLater(function() { filterInput.forceActiveFocus() })
  }

  function keybindingsTitle() {
    var entry = root.item("learn.keybindings")
    return (entry && entry.label) ? entry.label : "Keybindings"
  }

  function refreshKeybindings() {
    if (keybindingsProc.running) {
      root.keybindingsRefreshPending = true
      return
    }
    root.keybindingsRefreshPending = false
    keybindingsProc.collected = ""
    keybindingsProc.command = ["omarchy-menu-keybindings", "--records"]
    keybindingsProc.running = true
  }

  function openKeybindings() {
    altHeld = false
    requestSerial += 1
    mode = "keybindings"
    dmenuPrompt = root.keybindingsTitle()
    dmenuOptions = root.keybindingsOptions
    dmenuMultiple = false
    dmenuOnChange = []
    dmenuChangeKey = ""
    dmenuSelected = []
    dmenuSaved = []
    selectionFile = ""
    doneFile = ""
    requestActive = false
    dmenuWidth = 800
    dmenuMaxHeight = 500
    activeMenu = "root"
    navStack = []
    filterText = ""
    selectedIndex = 0
    cursorActive = true
    panel.cardTop = -1
    panel.maxRowsHeight = -1
    root.disarmPointer()
    isOpen = true
    rebuildDisplay()
    keybindingsPreloadTimer.stop()
    root.refreshKeybindings()

    Qt.callLater(function() { filterInput.forceActiveFocus() })
  }
  ListModel { id: displayModel }

  // The selection pill glides between rows, but a rebuilt list (new submenu,
  // new search) should show it in place at once rather than fly in from the old row.
  property bool highlightSnap: true
  function snapHighlight() {
    root.highlightSnap = true
    highlightSnapTimer.restart()
  }
  Timer { id: highlightSnapTimer; interval: 60; onTriggered: root.highlightSnap = false }
  // A background rebuild (guards, providers) can open the snap window at any
  // moment; a move the user makes must still glide.
  function endHighlightSnap() {
    highlightSnapTimer.stop()
    root.highlightSnap = false
  }

  // ----------------------------------------------------------- route surface
  //
  // The menu is opened through the standard plugin lifecycle:
  // `omarchy-shell shell summon omarchy.menu '{"menu":"system"}'`.
  // Callers may pass a real id (`system`, `setup.power`) or an alias declared
  // in JSONC (`power`, `reminder-set`). Unknown strings fall through to the
  // id-as-route behavior so misspellings still attempt to open the literal id.
  function resolveRoute(input) {
    return MenuModel.resolveRoute(root.items, root.itemOrder, input)
  }

  function openRoute(initialMenu) {
    var id = root.resolveRoute(initialMenu)
    var entry = root.items[id]
    // If the resolved id is an action (i.e. the user invoked an alias for
    // a leaf, e.g. `omarchy menu summon screenrecord-stop`), run it directly
    // instead of opening an action with no children.
    if (entry && entry.kind === "action" && entry.action) {
      root.cancel()
      root.runAction(entry.action)
      return "ok"
    }
    // If it's a link (a redirect to another menu), follow the link.
    if (entry && entry.kind === "link" && entry.target) id = entry.target
    root.pendingInitialMenu = id
    root.openExistingMenu(id)
    return "ok"
  }

  function disarmPointer() {
    pointerGate.reset()
  }

  function selectUnderPointer(point) {
    resultList.forceLayout()
    var at = resultList.contentItem.mapFromItem(null, point.x, point.y)
    var index = resultList.indexAt(at.x, at.y)
    var item = resultList.itemAtIndex(index)
    if (item) root.selectFromPointer(index, item, item.mapFromItem(null, point.x, point.y))
  }

  function selectFromPointer(index, item, mouse) {
    if (!pointerGate.moved(item, mouse)) return
    if (!root.rowSelectable(index)) return
    root.springOmega = 120 // the pointer is already there: ~60 ms instead of the keyboard's ~150
    root.endHighlightSnap()
    root.cursorActive = true
    root.selectedIndex = index
  }

  // Spotlight-style file hits (polish-32): fd over Home (skips hidden and .gitignored
  // paths), listed under the menu rows while a root search is typed. Stale hits stay
  // visible, re-filtered by the current text, until fd answers — no height jumps per key.
  property var fileHits: []
  property string fileQuery: ""
  property string fileAnswered: ""
  readonly property int fileRowLimit: 6

  function queueFileSearch() {
    var q = root.filterText.trim()
    root.fileQuery = (!root.dmenuActive && root.activeMenu === "root" && q.length >= 2) ? q : ""
    if (root.fileQuery) fileDebounce.restart()
    else root.fileHits = []
  }

  function startFileSearch() {
    var q = root.fileQuery
    if (!q) return
    if (fileProc.running) { fileProc.running = false; return } // onExited restarts with the newest text
    var latin = root.latinQuery(q)
    var esc = function(s) { return s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&") }
    var args = ["fd", "-i", "-t", "f", "-t", "d", "--max-results", "300", "-E", "node_modules"]
    args = latin !== q ? args.concat(["--", esc(q) + "|" + esc(latin)]) : args.concat(["-F", "--", q])
    fileProc.query = q
    fileProc.collected = ""
    fileProc.command = args.concat([Quickshell.env("HOME")])
    fileProc.running = true
  }

  function fileIconFor(name, isDir) {
    if (isDir) return "folder"
    var ext = name.indexOf(".") > 0 ? name.substring(name.lastIndexOf(".") + 1).toLowerCase() : ""
    var groups = {
      "image-x-generic": "png jpg jpeg gif webp svg bmp heic avif tiff",
      "video-x-generic": "mp4 mkv webm mov avi",
      "audio-x-generic": "mp3 flac ogg oga wav m4a opus",
      "application-pdf": "pdf",
      "x-office-document": "doc docx odt rtf",
      "x-office-spreadsheet": "xls xlsx ods csv",
      "x-office-presentation": "ppt pptx odp",
      "package-x-generic": "zip tar gz xz zst 7z rar",
      "text-html": "html htm",
      "text-x-script": "sh py js ts qml lua cs c cpp h rs go java json toml yaml yml"
    }
    for (var icon in groups)
      if (ext && (" " + groups[icon] + " ").indexOf(" " + ext + " ") >= 0) return icon
    return "text-x-generic"
  }

  function fileRowsFor(rawQuery) {
    var q = rawQuery.toLowerCase()
    var l = root.latinQuery(rawQuery).toLowerCase()
    var home = Quickshell.env("HOME")
    var hits = []
    for (var i = 0; i < root.fileHits.length; i++) {
      var raw = root.fileHits[i]
      var isDir = raw.charAt(raw.length - 1) === "/"
      var path = isDir ? raw.substring(0, raw.length - 1) : raw
      var name = path.substring(path.lastIndexOf("/") + 1)
      var n = name.toLowerCase()
      var at = n.indexOf(q)
      if (at < 0) at = n.indexOf(l)
      if (at < 0) continue
      // Name starts with the query > a word inside it starts with it > anywhere; then shallower paths.
      var score = at === 0 ? 0 : (/[\s._\-]/.test(n.charAt(at - 1)) ? 1 : 2)
      hits.push({ path: path, name: name, isDir: isDir, score: score, depth: path.split("/").length })
    }
    hits.sort(function(a, b) { return a.score - b.score || a.depth - b.depth || a.name.length - b.name.length })
    return hits.slice(0, root.fileRowLimit).map(function(h, k) {
      var dir = h.path.substring(0, h.path.lastIndexOf("/"))
      return {
        itemId: "file." + h.path, kind: "file", icon: "", iconFont: "",
        appIcon: root.fileIconFor(h.name, h.isDir), appId: "", label: h.name, target: h.path,
        detail: dir.indexOf(home) === 0 ? "~" + dir.substring(home.length) : dir,
        path: "", childCount: 0, action: "", provider: "", score: 100000 + k, section: ""
      }
    })
  }

  Timer { id: fileDebounce; interval: 120; onTriggered: root.startFileSearch() }

  Process {
    id: fileProc
    property string query: ""
    property string collected: ""
    stdout: SplitParser {
      onRead: function(line) { fileProc.collected += line + "\n" }
    }
    onExited: {
      if (fileProc.query !== root.fileQuery) { root.startFileSearch(); return }
      root.fileAnswered = fileProc.query
      root.fileHits = fileProc.collected.split("\n").filter(function(s) { return s.length > 0 })
      if (root.isOpen && !root.dmenuActive) root.rebuildDisplay()
    }
  }

  // Spotlight-style preview pane (polish-32 stage 2): opens to the right of the list
  // while a file row is selected and shows it via polish-bin/menu-preview — rendered
  // markdown, document/PDF first page, picture, text, or folder contents.
  readonly property int previewWidth: Style.space(330)
  readonly property bool previewActive: (root.isOpen || panel.closing) && !root.dmenuActive && root.activeMenu === "root"
    && !!root.previewRow && root.previewRow.kind === "file"
  property var previewRow: null
  property string previewKind: "" // image | markdown | plain | code | folder | none; "" while loading
  property string previewBody: ""
  property string previewMeta: ""

  function syncPreview() {
    var ok = root.cursorActive && root.selectedIndex >= 0 && root.selectedIndex < displayModel.count
    var r = ok ? displayModel.get(root.selectedIndex) : null
    var next = r ? { kind: r.kind, label: r.label, detail: r.detail, icon: r.icon, iconFont: r.iconFont, appIcon: r.appIcon, target: r.target } : null
    var prevPath = root.previewRow && root.previewRow.kind === "file" ? root.previewRow.target : ""
    root.previewRow = next
    var path = next && next.kind === "file" ? next.target : ""
    if (path === prevPath) return
    root.previewKind = ""
    root.previewBody = ""
    root.previewMeta = ""
    if (path) previewDebounce.restart()
  }
  onSelectedIndexChanged: syncPreview()
  onCursorActiveChanged: syncPreview()
  onLayoutSerialChanged: syncPreview()

  function startPreview() {
    var path = root.previewRow && root.previewRow.kind === "file" ? root.previewRow.target : ""
    if (!path) return
    if (previewProc.running) { previewProc.running = false; return } // onExited restarts
    previewProc.path = path
    previewProc.collected = ""
    previewProc.command = [Quickshell.env("HOME") + "/.config/omarchy/polish-bin/menu-preview", path]
    previewProc.running = true
  }

  function compactMarkdown(md) {
    var fenced = false
    return md.split("\n").map(function(line) {
      if (/^\s*(```|~~~)/.test(line)) fenced = !fenced
      if (fenced) return line
      return line.replace(/^(#{1,6})(\s)/, function(_, h, sp) { return (h.length === 1 ? "###" : "####") + sp })
    }).join("\n")
  }

  function formatSize(bytes) {
    var units = ["bytes", "KB", "MB", "GB"], i = 0, n = Number(bytes)
    while (n >= 1000 && i < units.length - 1) { n /= 1000; i++ }
    return (i === 0 ? n : n.toFixed(n < 10 ? 1 : 0)) + " " + units[i]
  }

  Timer { id: previewDebounce; interval: 70; onTriggered: root.startPreview() }

  Process {
    id: previewProc
    property string path: ""
    property string collected: ""
    stdout: SplitParser {
      onRead: function(line) { previewProc.collected += line + "\n" }
    }
    onExited: {
      var current = root.previewRow && root.previewRow.kind === "file" ? root.previewRow.target : ""
      if (previewProc.path !== current) { if (current) previewDebounce.restart(); return }
      var lines = previewProc.collected.split("\n")
      var meta = (lines[1] || "").split("\t")
      var date = meta[1] ? Qt.formatDateTime(new Date(Number(meta[1]) * 1000), "d MMM yyyy, HH:mm") : ""
      var kind = lines[0] || "none"
      root.previewMeta = (kind === "folder" ? meta[0] + " items" : root.formatSize(meta[0])) + (date ? "  ·  " + date : "")
      root.previewBody = lines.slice(3).join("\n").replace(/\n+$/, "")
      root.previewKind = kind
    }
  }

  Process {
    id: providerProc
    property string menuId: ""
    property string providerKey: ""
    property string collected: ""
    property int revision: 0
    stdout: SplitParser {
      onRead: function(data) { providerProc.collected += data + "\n" }
    }
    onExited: {
      if (providerProc.revision === root.providerRevision) {
        root.mergeProviderRows(providerProc.collected, providerProc.menuId, providerProc.providerKey)
        if (root.filterText.trim()) root.loadProvidersForSearch()
      }
      root.startNextProvider()
    }
  }

  Process {
    id: selectionProc
    property int serial: 0
    property string changeKey: ""
    property var selected: []
    property var queue: []
    property string collected: ""

    function requestedSelection() {
      for (var i = queue.length - 1; i >= 0; i--) {
        if (queue[i].key === root.dmenuChangeKey) return queue[i].selected
      }
      if (running && changeKey === root.dmenuChangeKey) return selected
      return root.dmenuSelected
    }

    function enqueue(values) {
      var selected = MenuModel.dmenuSelections(root.dmenuOptions, values, true)
      queue = queue.concat([{
        serial: root.requestSerial, key: root.dmenuChangeKey, selected: selected,
        command: root.dmenuOnChange.concat([JSON.stringify(selected)])
      }])
      if (!running) startNext()
    }

    function startNext() {
      if (queue.length === 0) return
      var change = queue[0]
      queue = queue.slice(1)
      serial = change.serial
      changeKey = change.key
      selected = change.selected
      collected = ""
      command = change.command
      running = true
    }

    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: selectionProc.collected = text
    }
    onExited: function(exitCode) {
      if (changeKey === root.dmenuChangeKey && root.dmenuActive && root.dmenuOnChange.length > 0) {
        if (exitCode === 0) {
          var applied = selected
          if (collected.trim()) {
            try { applied = JSON.parse(collected) } catch (error) { applied = root.dmenuSelected }
          }
          if (Array.isArray(applied))
            root.dmenuSelected = MenuModel.dmenuSelections(root.dmenuOptions, applied, true)
          root.dmenuSaved = root.dmenuSelected
        } else {
          root.dmenuSelected = root.dmenuSaved
        }
        root.updateDmenuChecks()
      }
      startNext()
    }
  }

  Process {
    id: resultProc
    onExited: {
      if (root.applySerial === root.requestSerial)
        root.isOpen = false
    }
  }

  // Keep keybinding records warm in memory so SUPER+K opens on the first frame
  // with no subprocess in the open path. Preloaded once after startup settles
  // and refreshed on Hyprland config/layout changes or language switches.
  Process {
    id: keybindingsProc
    property string collected: ""
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: keybindingsProc.collected = text
    }
    onExited: function(exitCode, exitStatus) {
      if (exitCode === 0 && exitStatus === 0 && keybindingsProc.collected.length > 0) {
        var firstLoad = !root.keybindingsLoaded
        if (keybindingsProc.collected !== root.keybindingsRaw) {
          var parsed = MenuModel.parseKeybindingsRecords(keybindingsProc.collected)
          root.keybindingsRaw = keybindingsProc.collected
          root.keybindingsEntries = parsed.entries
          root.keybindingsOptions = parsed.options
          root.keybindingsLoaded = true
          if (root.opened && root.mode === "keybindings") {
            if (firstLoad) {
              panel.cardTop = -1
              panel.maxRowsHeight = -1
            }
            root.dmenuOptions = root.keybindingsOptions
            root.rebuildDisplay()
          }
        } else if (firstLoad) {
          root.keybindingsLoaded = true
        }
      }
      if (root.keybindingsRefreshPending) Qt.callLater(function() { root.refreshKeybindings() })
    }
  }

  Timer {
    id: keybindingsPreloadTimer
    interval: 1000
    repeat: false
    running: true
    onTriggered: root.refreshKeybindings()
  }

  Timer {
    id: keybindingsRefreshTimer
    interval: 250
    repeat: false
    onTriggered: root.refreshKeybindings()
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (!event || !event.name) return
      var name = String(event.name)
      if (name === "configreloaded" || name.indexOf("activelayout") !== -1)
        keybindingsRefreshTimer.restart()
    }
  }

  PointerMoveGate {
    id: pointerGate
    // Not the card: its open animation scales it under a resting pointer, which
    // read as movement and selected whatever row was under the cursor (Setup).
    referenceItem: pointerFrame
  }

  onAppLibraryChanged: if (root.appLibrary && root.isOpen) root.loadProviderForMenu(root.activeMenu)

  Connections {
    target: root.appLibrary
    function onAppsChanged() {
      if (root.providersLoaded["apps"]) root.mergeAppRows()
    }
    function onRemovalNeedsTerminal() {
      if (root.opened) root.cancel()
    }
  }

  // The JSONC sources are watched so live edits to the default file (or the
  // user extension at ~/.config/omarchy/extensions/omarchy-menu.jsonc) take
  // effect without restarting the shell.
  FileView {
    id: defaultMenuFile
    path: root.defaultMenuPath
    watchChanges: true
    printErrors: false
    onLoaded: { root.defaultMenuItems = MenuModel.keepMenuRows(root.defaultMenuItems, text(), true); root.defaultMenuSettled = true; root.rebuildItemsFromSources() }
    // A user file that loaded first held its evaluation for this one.
    onLoadFailed: { root.defaultMenuSettled = true; if (root.userMenuSettled) root.evaluateGuards() }
    onFileChanged: reload()
  }

  FileView {
    id: userMenuFile
    path: root.userMenuPath
    watchChanges: true
    printErrors: false
    onLoaded: { root.userMenuItems = MenuModel.keepMenuRows(root.userMenuItems, text(), false); root.userMenuSettled = true; root.rebuildItemsFromSources() }
    onLoadFailed: { root.userMenuItems = []; root.userMenuSettled = true; root.rebuildItemsFromSources() }
    onFileChanged: reload()
  }

  // The language choice and its catalog are watched the same way, so
  // picking a language under Setup retitles the menu with no shell restart.
  FileView {
    id: languageFile
    path: root.languagePath
    watchChanges: true
    printErrors: false
    onLoaded: root.setLanguage(text())
    onLoadFailed: root.setLanguage("")
    onFileChanged: reload()
  }

  FileView {
    id: menuCatalogFile
    path: root.omarchyPath + "/default/i18n/" + root.language + "/menu.json"
    watchChanges: true
    printErrors: false
    onLoaded: { root.menuCatalog = root.parseCatalog(text()); root.rebuildItemsFromSources(true) }
    onLoadFailed: { root.menuCatalog = ({}); root.rebuildItemsFromSources(true) }
    onFileChanged: reload()
  }

  // ---------------------------------------------------------------- guards
  //
  // `when:` (visibility) and `checked:` (✓ marker) are bash expressions the
  // shell wasn't allowed to evaluate before the perf rewrite. Now the shell
  // batches them into one bash subprocess per (re)load so the open path
  // never has to wait on them.

  property var whenResults: ({})       // id → true|false (allow visibility)
  property var checkedResults: ({})    // id → true|false (show ✓)
  property var disabledResults: ({})   // id → true|false (dim, skip cursor)
  property bool guardsPending: false

  function evaluateGuards() {
    // Process ignores a command change while it is running, and `collected`
    // belongs to the run in flight, so a second evaluation cannot overwrite
    // the first: it would throw away the lines already read and never start.
    // The surviving tail then lands as the whole answer, and every id lost
    // with it goes back to showing, since a `when:` only hides on an explicit
    // false. Wait for the run in flight and evaluate once it lands instead.
    if (guardProc.running) {
      root.guardsPending = true
      return
    }
    root.guardsPending = false

    var script = MenuModel.guardScript(root.items)
    if (!script) {
      root.whenResults = ({})
      root.checkedResults = ({})
      root.disabledResults = ({})
      return
    }
    guardProc.collected = ""
    guardProc.command = ["bash", "-lc", script]
    guardProc.running = true
  }

  Process {
    id: guardProc
    property string collected: ""
    stdout: SplitParser {
      onRead: function(data) { guardProc.collected += data + "\n" }
    }
    onExited: function(exitCode, exitStatus) {
      // A batch that was killed rather than finished has only told us about
      // the rows it reached, and a row whose `when:` went unanswered shows.
      // Keep the last complete set rather than let a half-read one through.
      // A signal leaves the exit code at 0, so the status is what tells us.
      if (exitCode !== 0 || exitStatus !== 0) {
        if (root.guardsPending) Qt.callLater(function() { root.evaluateGuards() })
        return
      }

      var nextWhen = ({})
      var nextChecked = ({})
      var nextDisabled = ({})
      var lines = guardProc.collected.split("\n")
      for (var i = 0; i < lines.length; i++) {
        var line = lines[i].trim()
        if (!line) continue
        var colon = line.lastIndexOf(":")
        if (colon < 0) continue
        var value = line.substring(colon + 1) === "1"
        var rest = line.substring(0, colon)
        var tagAt = rest.lastIndexOf(":")
        if (tagAt < 0) continue
        var id = rest.substring(0, tagAt)
        var tag = rest.substring(tagAt + 1)
        if (tag === "w") nextWhen[id] = value
        else if (tag === "c") nextChecked[id] = value
        else if (tag === "d") nextDisabled[id] = value
      }
      root.whenResults = nextWhen
      root.checkedResults = nextChecked
      root.disabledResults = nextDisabled
      if (root.isOpen) root.rebuildDisplay()
      // Run the evaluation that had to stand aside. Deferred by a turn so the
      // process is settled before its command is set again.
      if (root.guardsPending) Qt.callLater(function() { root.evaluateGuards() })
    }
  }
  OverlayWindow {
    id: panel
    // Set only in syncPresent(), never bound: a binding on isOpen could unmap the surface
    // before the handler below starts the closing fade.
    shown: present
    property bool present: false
    // Closing: the surface stays mapped for a short fade, without the keyboard.
    property bool closing: false
    property real fade: 1
    shownKeyboardFocus: closing ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
    function syncPresent() {
      if (root.isOpen && root.rowsLoaded) {
        closeFade.stop(); closing = false; fade = 1; present = true
      } else if (present && !closing) {
        if (Style.duration(120) === 0) present = false
        else { closing = true; closeFade.restart() }
      }
    }
    NumberAnimation {
      id: closeFade
      target: panel; property: "fade"; from: 1; to: 0
      duration: Style.duration(120); easing.type: Easing.OutCubic
      onFinished: { panel.closing = false; panel.present = false; panel.fade = 1 }
    }
    WlrLayershell.namespace: "omarchy-menu"
    Connections {
      target: root
      function onIsOpenChanged() {
        if (root.isOpen) {
          settleTimer.restart()
          // Super+Space and Super+K share this window: a reopen must take the new size at
          // once, not morph from the previous menu's card (polish-35).
          panel.cardTop = -1; panel.maxRowsHeight = -1; panel.settled = false
        } else panel.settled = false
        panel.syncPresent()
      }
      function onRowsLoadedChanged() { panel.syncPresent() }
    }
    // False from a fresh open until the card has its first size; a menu opened over an
    // open one (Super+K over Super+Space) keeps true, so that switch still morphs.
    property bool settled: false
    Timer { id: settleTimer; interval: 50; onTriggered: panel.settled = true }

    // The card opens centered exactly as always. The first search keystroke
    // or submenu move freezes the top line where it currently sits — from
    // then on the card grows and shrinks downward instead of re-centering
    // on every resize, which made the menu jump around. The rows height is
    // frozen at the same moment, so the starting menu also caps how tall the
    // card may grow from there. Closing or changing screens unfreezes both.
    property int cardTop: -1
    property int maxRowsHeight: -1
    readonly property int centeredTop: Math.max(Style.gapsOut, Math.round((height - root.cardHeight) / 2))
    readonly property int effectiveCardTop: cardTop >= 0 ? cardTop : centeredTop
    function freezeCardTop() {
      if (root.mode === "keybindings" && !root.keybindingsLoaded) return
      if (shown && cardTop < 0) {
        cardTop = effectiveCardTop
        maxRowsHeight = root.visibleRowsHeight
      }
    }
    onShownChanged: if (!shown) { cardTop = -1; maxRowsHeight = -1; root.previewRow = null }
    onTargetScreenChanged: { cardTop = -1; maxRowsHeight = -1 }

    Rectangle {
      id: pointerFrame
      anchors.fill: parent
      opacity: panel.shown ? panel.fade : 0
      color: root.scrim
    }

    MouseArea {
      anchors.fill: parent
      enabled: root.isOpen
      onClicked: root.cancel()
    }

    // Layer surfaces get no compositor shadow, so the card draws its own.
    RectangularShadow {
      anchors.fill: card
      opacity: panel.shown ? panel.fade : 0
      transformOrigin: Item.Top
      scale: card.scale
      radius: card.radius
      offset.y: Style.space(12)
      blur: Style.space(40)
      spread: -Style.space(4)
      color: Qt.rgba(0, 0, 0, 0.08) // under the liquid-glass mask threshold (0.12, hypr/liquidglass.lua); was 0.2 : 0.5
    }

    BorderSurface {
      id: card
      opacity: panel.shown ? panel.fade : 0
      // The preview pane widens the card to the right; the card stays centered like Spotlight.
      width: root.cardWidth + (root.previewActive ? root.previewWidth : 0)
      Behavior on width { enabled: panel.settled; NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic } }
      height: Math.min(root.cardHeight, panel.height - Style.gapsOut - panel.effectiveCardTop)
      radius: root.cardRadius
      x: Math.round((parent.width - width) / 2)
      y: panel.effectiveCardTop
      // Grow and shrink smoothly between submenus and search results (the top is
      // frozen by then, so the card only changes at the bottom edge).
      Behavior on height { enabled: panel.settled && panel.cardTop >= 0; NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic } }
      // Spotlight-like entrance: settle from slightly smaller while the layer fades in.
      transformOrigin: Item.Top
      scale: root.isOpen ? 1 : 0.97
      Behavior on scale { NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
      color: root.background
      borderSpec: root.borderSpec
      padding: root.contentMargin

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.BackButton
        onClicked: function(mouse) {
          if (!root.deleteConfirmOpen && (mouse.button === Qt.RightButton || mouse.button === Qt.BackButton)) {
            root.goBack()
          }
        }
      }

      Item {
        id: keyCatcher
        anchors.fill: parent
        z: root.deleteConfirmOpen ? 20 : 0

        // Focus is on filterInput, which forwards every key here first.
        Keys.onReleased: function(event) {
          if (event.key === Qt.Key_Alt) root.altHeld = false
        }

        Keys.onPressed: function(event) {
          root.altHeld = event.key === Qt.Key_Alt || (event.modifiers & Qt.AltModifier) !== 0

          if (root.deleteConfirmOpen) {
            // Swallow the rest too, or it would type into the search line behind the dialog.
            deleteConfirm.handleKey(event)
            event.accepted = true
            return
          }

          if (event.key === Qt.Key_Delete) {
            root.requestDeleteSelected()
            event.accepted = true
          } else if (event.key === Qt.Key_Escape) {
            if (root.filterText) root.setFilter("")
            else root.cancel()
            event.accepted = true
          } else if (Util.editsFilter(event, root.filterText)) {
            root.setFilter(Util.editedFilter(event, root.filterText))
            event.accepted = true
          } else if ((event.key === Qt.Key_Backspace || Util.readingKey(event) === Qt.Key_Left) && !root.filterText) {
            root.goBack()
            event.accepted = true
          } else if (event.key === Qt.Key_Up) {
            root.select(-1)
            event.accepted = true
          } else if (event.key === Qt.Key_Down) {
            root.select(1)
            event.accepted = true
          } else if (event.key === Qt.Key_PageUp) {
            root.select(-6)
            event.accepted = true
          } else if (event.key === Qt.Key_PageDown) {
            root.select(6)
            event.accepted = true
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || Util.readingKey(event) === Qt.Key_Right) {
            if (root.dmenuActive) {
              if (root.mode === "input") root.applyDmenuSelection(root.filterText)
              else if (displayModel.count > 0) root.activateIndex(root.cursorActive ? root.selectedIndex : 0)
            } else if (root.cursorActive) root.activateIndex(root.selectedIndex)
            else root.settleCursor()
            event.accepted = true
          }
        }

        // user: a macOS alert instead of Ui/ConfirmDialog (user.dock/MacAlert.qml).
        DockUi.MacAlert {
          id: deleteConfirm
          anchors.fill: parent
          opened: root.deleteConfirmOpen
          z: 10
          message: Commons.I18n.t("common.uninstallConfirm").arg((root.deleteTarget && root.deleteTarget.label) || "")
          iconSource: root.deleteTarget && root.deleteTarget.icon && root.appLibrary ? root.appIconSource(root.deleteTarget.icon) : ""
          confirmText: Commons.I18n.t("common.uninstall")
          fontFamily: root.fontFamily
          onCanceled: root.cancelDelete()
          onConfirmed: root.confirmDelete()
        }
      }

      Item {
        id: previewClip
        anchors.left: listColumn.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: card.contentTopInset
        anchors.bottomMargin: card.contentBottomInset
        anchors.rightMargin: card.contentRightInset
        clip: true
        visible: width > 1

        Item {
          id: previewPane
          readonly property var row: root.previewRow
          readonly property bool isFile: !!row && row.kind === "file"
          readonly property bool showsImage: isFile && root.previewKind === "image"
          readonly property bool showsText: isFile && root.previewKind !== "image" && root.previewKind !== "none" && root.previewKind !== "" && root.previewBody.length > 0
          readonly property bool proseText: root.previewKind === "markdown" || root.previewKind === "plain"
          x: Style.space(12)
          width: root.previewWidth - card.contentRightInset - Style.space(12)
          height: parent.height
          opacity: root.previewActive ? 1 : 0
          Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }

          Rectangle {
            width: Style.spacing.hairline
            height: parent.height
            x: -Style.space(6)
            color: Util.alpha(root.foreground, 0.12)
          }

          // Contents: picture, text excerpt / folder listing, or a large icon.
          Item {
            id: previewStage
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: previewInfo.top
            anchors.leftMargin: Style.space(6)
            anchors.bottomMargin: Style.space(12)

            Image {
              anchors.fill: parent
              visible: previewPane.showsImage
              source: previewPane.showsImage ? Util.fileUrl(root.previewBody) : ""
              sourceSize.width: width * Screen.devicePixelRatio
              sourceSize.height: height * Screen.devicePixelRatio
              fillMode: Image.PreserveAspectFit
              asynchronous: true
              cache: false
            }

            // Markdown: formatted, straight on the glass like Spotlight's text previews; headings are demoted
            // (h1 → h3, the rest → h4) so they stay just above body text.
            Rectangle {
              id: mdPage
              anchors.fill: parent
              visible: previewPane.showsText && root.previewKind === "markdown"
              color: "transparent"
              clip: true

              Text {
                x: Style.space(10)
                y: Style.space(10)
                width: mdPage.width - Style.space(20)
                textFormat: Text.MarkdownText
                text: mdPage.visible ? root.compactMarkdown(root.previewBody) : ""
                color: root.foreground
                linkColor: root.selectedBackground
                font.family: root.fontFamily
                font.pixelSize: Style.space(12)
                wrapMode: Text.Wrap
              }
            }

            Rectangle {
              anchors.fill: parent
              visible: previewPane.showsText && root.previewKind !== "markdown"
              color: "transparent"
              clip: true

              // Markdown renders formatted (Qt's CommonMark/GFM), prose wraps, code keeps its lines.
              Text {
                anchors.fill: parent
                anchors.margins: Style.space(12)
                textFormat: Text.PlainText
                text: previewPane.showsText && root.previewKind !== "markdown" ? root.previewBody : ""
                color: root.foreground
                opacity: previewPane.proseText ? 1 : 0.85
                font.family: root.previewKind === "code" ? "JetBrainsMono Nerd Font" : root.fontFamily
                font.pixelSize: root.previewKind === "code" ? Style.space(11) : Style.space(13)
                lineHeight: root.previewKind === "code" ? 1.15 : 1.3
                wrapMode: previewPane.proseText ? Text.Wrap : Text.NoWrap
                elide: previewPane.proseText ? Text.ElideNone : Text.ElideRight
                clip: true
              }
            }

            Image {
              anchors.centerIn: parent
              width: Style.space(96)
              height: width
              visible: !previewPane.showsImage && !previewPane.showsText && previewPane.isFile
              source: visible && root.appLibrary ? root.appIconSource(previewPane.row.appIcon) : ""
              sourceSize.width: width * Screen.devicePixelRatio
              sourceSize.height: height * Screen.devicePixelRatio
              fillMode: Image.PreserveAspectFit
            }

          }

          Column {
            id: previewInfo
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: Style.space(6)
            anchors.bottomMargin: Style.space(4)
            spacing: Style.space(3)

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: previewPane.row ? previewPane.row.label : ""
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.space(15)
              font.weight: Font.DemiBold
              wrapMode: Text.WrapAnywhere
              maximumLineCount: 2
              elide: Text.ElideRight
            }

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: root.previewMeta || " "
              color: root.foreground
              opacity: 0.55
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              elide: Text.ElideRight
            }

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: previewPane.row ? previewPane.row.detail : ""
              color: root.foreground
              opacity: 0.4
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              elide: Text.ElideMiddle
            }
          }
        }
      }

      Column {
        id: listColumn
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: root.cardWidth - card.contentLeftInset - card.contentRightInset
        anchors.topMargin: card.contentTopInset
        anchors.bottomMargin: card.contentBottomInset
        anchors.leftMargin: card.contentLeftInset
        spacing: root.contentSpacing
        // The card height glides; keep rows (and the sliding submenu) inside it meanwhile.
        clip: true

        // Search field: a soft capsule with an SF Symbols magnifying glass; the input is
        // 4.5's FilterInput (input methods, preedit) instead of a plain Text.
        Rectangle {
          width: parent.width
          height: root.headerHeight
          radius: root.cornerRadius
          color: Util.alpha(root.foreground, 0.07)

          Text {
            id: searchGlyph
            textFormat: Text.PlainText
            // user: in a submenu 4.6's back button takes the magnifier's place
            visible: !backButton.visible
            anchors.left: parent.left
            anchors.leftMargin: Style.space(11)
            anchors.verticalCenter: parent.verticalCenter
            text: String.fromCodePoint(0x1002AB)
            color: root.foreground
            opacity: 0.5
            font.family: "SF Pro"
            font.pixelSize: Style.space(15)
          }

          PanelActionButton {
            id: backButton
            visible: root.activeMenu !== "root"
            enabled: !root.deleteConfirmOpen
            anchors.left: parent.left
            anchors.leftMargin: Style.space(4)  // user: inside the search capsule
            anchors.verticalCenter: parent.verticalCenter
            iconText: Commons.I18n.rightToLeft ? "→" : "←"
            tooltipText: Commons.I18n.t("common.back")
            foreground: Util.alpha(root.foreground, 0.55)
            hoverColor: root.selectedText
            fontFamily: root.fontFamily
            fontSize: Style.font.heading
            onClicked: root.goBack()
          }

          FilterInput {
            id: filterInput
            anchors.left: backButton.visible ? backButton.right : searchGlyph.right  // user: glyph or back button
            anchors.leftMargin: backButton.visible ? Style.space(4) : Style.space(8)
            anchors.right: parent.right
            anchors.rightMargin: Style.space(11)
            anchors.verticalCenter: parent.verticalCenter
            keyHandler: keyCatcher
            // Input-method commits bypass key handling, so the dialog has to refuse them here.
            readOnly: root.deleteConfirmOpen
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.space(15)
            onTextChanged: if (text !== root.filterText) root.setFilter(text)
          }

          Text {
            textFormat: Text.PlainText
            anchors.fill: filterInput
            verticalAlignment: Text.AlignVCenter
            visible: !root.filterText && !filterInput.preeditText
            text: root.dmenuActive ? (root.dmenuPrompt + "…") : ((root.item(root.activeMenu) ? (root.item(root.activeMenu).title || root.item(root.activeMenu).label) : "Go") + "…")
            color: root.foreground
            opacity: 0.5
            font.family: root.fontFamily
            font.pixelSize: Style.space(15)
            elide: Text.ElideRight
          }
        }

        Item {
          id: listPane
          width: parent.width
          height: root.visibleRowsHeight
          transform: Translate { id: navShift }

          // One selection pill for the whole list, under the rows; the selected row
          // moves it (rowY/rowHeight), so it glides instead of jumping.
          Item {
            anchors.fill: parent
            clip: true

            Rectangle {
              id: selectionPill
              property real rowY: 0
              property real rowHeight: 0
              y: pillY.value - resultList.contentY
              width: parent.width
              height: pillHeight.value
              radius: root.cornerRadius
              color: root.selectedBackground
              visible: root.cursorActive && displayModel.count > 0
              Follower { id: pillY; omega: root.springOmega; target: selectionPill.rowY; onTargetChanged: if (root.highlightSnap) snap() }
              Follower { id: pillHeight; omega: root.springOmega; target: selectionPill.rowHeight; onTargetChanged: if (root.highlightSnap) snap() }
            }
          }

          ListView {
            id: resultList
            anchors.fill: parent
            model: displayModel
            clip: true
            spacing: root.rowSpacing
            boundsBehavior: Flickable.StopAtBounds

            // Mouse wheel: glide on the same spring as the keyboard instead of jumping
            // by notches. Touchpads report pixel deltas and keep 1:1 scrolling.
            WheelHandler {
              acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
              onWheel: function(event) {
                if (event.pixelDelta.y !== 0) {
                  scrollFollower.following = false
                  resultList.contentY = Math.max(resultList.originY, Math.min(resultList.contentY - event.pixelDelta.y,
                    resultList.originY + Math.max(0, resultList.contentHeight - resultList.height)))
                  return
                }
                var maxY = resultList.originY + Math.max(0, resultList.contentHeight - resultList.height)
                if (!scrollFollower.following || Math.abs(scrollFollower.value - resultList.contentY) > 0.5) {
                  scrollFollower.target = resultList.contentY
                  scrollFollower.snap()
                }
                root.springOmega = 28
                scrollFollower.following = true
                scrollFollower.target = Math.max(resultList.originY, Math.min(scrollFollower.target - event.angleDelta.y / 120 * root.baseRowHeight * 2.5, maxY))
              }
            }


            section.property: "section"
            section.criteria: ViewSection.FullString
            section.delegate: Item {
              required property string section

              width: ListView.view.width
              height: section ? root.dividerHeight : 0
              visible: !!section

              Rectangle {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(4)
                anchors.right: parent.right
                anchors.rightMargin: Style.space(4)
                anchors.verticalCenter: parent.verticalCenter
                height: Style.spacing.hairline
                color: Util.alpha(root.foreground, 0.2)
              }
            }

            delegate: BorderSurface {
              id: row
              required property int index
              required property string itemId
              required property string kind
              required property string icon
              required property string iconFont
              required property string appIcon
              required property string appId
              required property string label
              required property string target
              required property string detail
              required property string path
              required property string action
              required property int childCount
              required property bool disabled

              readonly property bool hasCursor: root.cursorActive && row.index === root.selectedIndex
              readonly property bool isApp: row.kind === "app"
              readonly property bool hasImage: row.isApp || row.kind === "file"
              readonly property bool hasIcon: row.icon.length > 0 || row.hasImage
              // Keybinding lists arrive as "KEYS<padding>→ Action", padded for a
              // monospace font. Split them into a label and a right-aligned shortcut.
              readonly property var shortcut: row.kind === "dmenu" ? row.label.match(/^(.+?)\s+→\s+(.+)$/) : null
              // Text turns to the pill's color when the pill is over this row, not when the
              // row becomes selected, so it never runs ahead of the moving pill. At rest it
              // follows the cursor: while a rebuilt list lays out, every new delegate sits at
              // y = 0 for a frame and the positional test lit them all (flicker on open).
              readonly property bool lit: selectionPill.visible
                && (pillY.running ? Math.abs(pillY.value - row.y) < row.height / 2 : row.hasCursor)
              readonly property color textColor: row.lit ? root.selectedText : root.foreground

              Binding { target: selectionPill; property: "rowY"; value: row.y; when: row.hasCursor; restoreMode: Binding.RestoreNone }
              Binding { target: selectionPill; property: "rowHeight"; value: row.height; when: row.hasCursor; restoreMode: Binding.RestoreNone }

              width: ListView.view.width
              height: root.rowHeightForDetail(row.itemId, row.detail)
              // Faded: the row is here to say the software is already
              // installed, not to be picked.
              opacity: row.disabled ? 0.4 : 1
              // The entry standing in for this row while Alt is held.
              readonly property var altVariant: root.altHeld && row.kind === "action" ? root.altVariantFor(row.itemId) : null
              radius: root.cornerRadius
              color: "transparent"
              borderSpec: row.hasCursor ? root.selectedBorderSpec : Border.none()

              Rectangle {
                visible: false
                width: Style.space(4)
                height: parent.height - Style.space(18)
                radius: Math.min(root.cornerRadius, Style.space(4))
                color: root.selectedBackground
                anchors.left: parent.left
                anchors.leftMargin: root.rowReservedBorderLeft + Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
              }

              Text {
                id: iconText
                textFormat: Text.PlainText
                visible: row.hasIcon && !row.hasImage
                readonly property string glyphFont: row.altVariant ? row.altVariant.iconFont : row.iconFont
                // user: iconFont "swatch:#rrggbb" paints the glyph in that color (accent color swatches).
                readonly property bool swatch: glyphFont.indexOf("swatch:") === 0
                text: row.altVariant ? row.altVariant.icon : row.icon
                // On the lit row a swatch of the accent itself would vanish: it takes the row's text color.
                color: swatch && !row.lit ? glyphFont.slice(7) : row.textColor
                Behavior on color { ColorAnimation { duration: Style.duration(90) } }
                font.family: glyphFont.length > 0 && !swatch ? glyphFont : root.fontFamily
                font.pixelSize: Style.space(15)
                width: Style.space(30)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                anchors.left: parent.left
                anchors.leftMargin: root.rowReservedBorderLeft + Style.space(6)
                y: contentColumn.y + labelText.y + (labelText.height - height) / 2

                // Nerd Font icons overhang their advance to the right, so centre
                // the ink instead, measured large as OpticalGlyph does.
                TextMetrics {
                  id: iconMetrics
                  font.family: iconText.font.family
                  font.pixelSize: iconText.font.pixelSize * 100
                  text: iconText.text
                }
                transform: Translate {
                  x: Math.round((iconMetrics.advanceWidth / 2 - (iconMetrics.tightBoundingRect.x + iconMetrics.tightBoundingRect.width / 2)) / 100)
                }
              }

              Image {
                id: appIconImage
                visible: row.hasImage
                width: Style.space(20)
                height: Style.space(20)
                fillMode: Image.PreserveAspectFit
                // Decode at physical pixels — a logical-size decode leaves
                // PNG icons upscaled and blurry on HiDPI displays.
                sourceSize.width: width * Screen.devicePixelRatio
                sourceSize.height: height * Screen.devicePixelRatio
                source: row.hasImage && root.appLibrary ? root.appIconSource(row.appIcon) : ""
                // Synchronous: async decodes in rebuilt/recycled delegates sometimes
                // never landed, leaving rows without icons. 20px icons decode instantly.
                anchors.left: parent.left
                anchors.leftMargin: root.rowReservedBorderLeft + Style.space(6) + (Style.space(30) - width) / 2
                y: contentColumn.y + labelText.y + (labelText.height - height) / 2
              }

              HoverHandler { id: rowHover }

              Column {
                id: contentColumn
                anchors.left: row.hasIcon ? iconText.right : parent.left
                anchors.leftMargin: row.hasIcon ? Style.space(6) : root.rowReservedBorderLeft + Style.space(18)
                anchors.right: row.shortcut ? shortcutText.left : (row.isApp ? uninstallButton.left : (root.isSnapshotRow(row.itemId) ? parent.right : trail.left))
                anchors.rightMargin: row.shortcut ? Style.space(12) : (root.isSnapshotRow(row.itemId) ? root.rowReservedBorderRight + Style.space(8) : Style.space(6))
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(3)

                Text {
                  id: labelText
                  textFormat: Text.PlainText
                  width: parent.width
                  text: row.shortcut ? row.shortcut[2] : (row.altVariant ? root.labelFor(row.altVariant) : row.label)
                  color: row.textColor
                  Behavior on color { ColorAnimation { duration: Style.duration(90) } }
                  font.family: root.fontFamily
                  font.pixelSize: Style.space(14)
                  elide: Text.ElideRight
                }

                Text {
                  textFormat: Text.PlainText
                  width: parent.width
                  // A parent path's separator points along the reading direction.
                  text: Commons.I18n.rightToLeft && row.kind !== "dmenu" ? row.detail.replace(/ › /g, " ‹ ") : row.detail
                  visible: root.showsDetail(row.itemId, row.detail)
                  // On the selected pill the subtitle follows the pill's text color.
                  color: row.textColor
                  Behavior on color { ColorAnimation { duration: Style.duration(90) } }
                  opacity: root.isSnapshotRow(row.itemId) ? 0.85 : (row.hasCursor ? 0.75 : 0.52)
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  elide: Text.ElideRight
                }
              }

              Text {
                id: shortcutText
                textFormat: Text.PlainText
                visible: !!row.shortcut
                text: row.shortcut ? row.shortcut[1] : ""
                color: row.textColor
                Behavior on color { ColorAnimation { duration: Style.duration(90) } }
                opacity: 0.55
                font.family: root.fontFamily
                font.pixelSize: Style.space(13)
                anchors.right: parent.right
                anchors.rightMargin: root.rowReservedBorderRight + Style.space(12)
                y: contentColumn.y + labelText.y + (labelText.height - height) / 2
              }

              Row {
                id: trail
                width: Style.space(14)
                anchors.right: parent.right
                anchors.rightMargin: root.rowReservedBorderRight + Style.space(8)
                y: contentColumn.y + labelText.y + (labelText.height - height) / 2
                spacing: 0

                Text {
                  textFormat: Text.PlainText
                  visible: false
                  text: row.childCount
                  color: root.foreground
                  opacity: 0.45
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                  textFormat: Text.PlainText
                  text: row.kind === "menu" || row.kind === "link" ? (Commons.I18n.rightToLeft ? "‹" : "›") : ""
                  color: row.textColor
                  Behavior on color { ColorAnimation { duration: Style.duration(90) } }
                  opacity: row.kind === "menu" || row.kind === "link" ? 0.36 : 0
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.heading
                  font.weight: Font.Normal
                  anchors.verticalCenter: parent.verticalCenter
                }
              }

              MouseArea {
                id: mouseArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: row.disabled ? Qt.ArrowCursor : Qt.PointingHandCursor
                onEntered: root.selectFromPointer(row.index, row, {
                  x: mouseArea.mouseX,
                  y: mouseArea.mouseY
                })
                onPositionChanged: function(mouse) {
                  root.selectFromPointer(row.index, row, mouse)
                }
                onClicked: function(mouse) {
                  if (row.disabled) return
                  root.altHeld = (mouse.modifiers & Qt.AltModifier) !== 0
                  root.cursorActive = true
                  root.selectedIndex = row.index
                  root.activateIndex(row.index, mouseArea.mapToItem(null, mouse.x, mouse.y))
                }
              }

              PanelActionButton {
                id: uninstallButton
                visible: row.isApp && !row.disabled && row.hasCursor && rowHover.hovered && !root.deleteConfirmOpen
                anchors.right: parent.right
                anchors.rightMargin: root.rowReservedBorderRight + Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                iconText: "󰆴"
                tooltipText: Commons.I18n.t("common.uninstall")
                foreground: Util.alpha(root.selectedText, 0.55)
                hoverColor: Commons.Color.urgent
                fontFamily: root.fontFamily
                onClicked: root.requestDeleteSelected()
              }
            }
          }

          Column {
            anchors.centerIn: parent
            spacing: Style.space(8)
            visible: displayModel.count === 0 && root.mode !== "input" && !(root.mode === "keybindings" && keybindingsProc.running && !root.keybindingsLoaded)

            Text {
              text: "󰈉"
              color: root.foreground
              opacity: 0.55
              font.family: root.fontFamily
              font.pixelSize: Style.font.displayLarge
              horizontalAlignment: Text.AlignHCenter
              width: Style.space(320)
            }

            Text {
              textFormat: Text.PlainText
              text: root.filterText ? Commons.I18n.t("common.noMatchesFor").arg(root.filterText) : Commons.I18n.t("menu.nothingHere")
              color: root.foreground
              opacity: 0.7
              font.family: root.fontFamily
              font.pixelSize: Style.font.title
              horizontalAlignment: Text.AlignHCenter
              width: Style.space(320)
            }
          }
        }

        Item {
          width: parent.width
          height: 0
        }
      }
    }
  }
}
