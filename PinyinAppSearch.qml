import QtQuick
import Quickshell
import qs.Common
import qs.Services
import "PinyinIndex.js" as PinyinIndex

Item {
    id: root

    property var pluginService: null
    property string pluginId: "pinyinAppSearch"
    property string trigger: ";"
    property int maxResults: 10
    property bool includeComments: true
    property bool pinyinOnly: false

    property var _appIndex: []
    property string _indexSignature: ""

    signal itemsChanged()

    Component.onCompleted: {
        loadSettings()
    }

    Connections {
        target: pluginService
        enabled: pluginService !== null
        function onPluginDataChanged(id) {
            if (id !== root.pluginId)
                return
            root.loadSettings()
            root._indexSignature = ""
            root.itemsChanged()
        }
    }

    Connections {
        target: AppSearchService
        function onCacheVersionChanged() {
            root._indexSignature = ""
            root.itemsChanged()
        }
    }

    function loadSettings() {
        if (!pluginService)
            return
        trigger = pluginService.loadPluginData(pluginId, "trigger", ";")
        maxResults = Math.max(1, pluginService.loadPluginData(pluginId, "maxResults", 10))
        includeComments = pluginService.loadPluginData(pluginId, "includeComments", true)
        pinyinOnly = pluginService.loadPluginData(pluginId, "pinyinOnly", false)
    }

    function getItems(query) {
        loadSettings()
        ensureIndex()

        if (!PinyinIndex.available())
            return []

        const trimmed = (query || "").toString().trim()
        if (!trimmed)
            return topApps()

        const scored = []
        for (let i = 0; i < _appIndex.length; i++) {
            const entry = _appIndex[i]
            const score = PinyinIndex.scoreDocument(entry.document, trimmed)
            if (score <= 0)
                continue
            scored.push({
                entry: entry,
                score: score + usageBonus(entry.app)
            })
        }

        scored.sort((a, b) => b.score - a.score)

        const results = []
        const limit = Math.min(maxResults, scored.length)
        for (let i = 0; i < limit; i++) {
            results.push(itemForEntry(scored[i].entry, scored[i].score))
        }
        return results
    }

    function executeItem(item) {
        if (!item)
            return

        const app = resolveDesktopEntry(item.data)
        if (!app)
            return

        try {
            SessionService.launchDesktopEntry(app)
            AppUsageHistoryData.addAppUsage(app)
        } catch (e) {
            ToastService.showError("Failed to launch application", item.name || "")
            console.warn("PinyinAppSearch: launch failed:", e)
        }
    }

    function topApps() {
        const entries = _appIndex.slice()
        entries.sort((a, b) => usageBonus(b.app) - usageBonus(a.app))

        const results = []
        const limit = Math.min(maxResults, entries.length)
        for (let i = 0; i < limit; i++) {
            results.push(itemForEntry(entries[i], 1000 + usageBonus(entries[i].app)))
        }
        return results
    }

    function ensureIndex() {
        const apps = AppSearchService.getVisibleApplications()
        const signature = buildSignature(apps)
        if (signature === _indexSignature)
            return

        const seen = {}
        const indexed = []

        for (let i = 0; i < apps.length; i++) {
            const app = apps[i]
            const appId = appIdentifier(app)
            if (!appId)
                continue
            if (seen[appId])
                continue
            seen[appId] = true

            indexed.push({
                app: app,
                id: appId,
                document: buildDocument(app)
            })
        }

        _appIndex = indexed
        _indexSignature = signature
    }

    function buildDocument(app) {
        const fields = [
            { text: app.name || "", weight: 1.0 },
            { text: app.genericName || "", weight: 0.72 },
            { text: app.id || "", weight: 0.45 },
            { text: app.execString || app.exec || "", weight: 0.38 }
        ]

        if (includeComments)
            fields.push({ text: app.comment || "", weight: 0.55 })

        const keywords = app.keywords || []
        for (let i = 0; i < keywords.length; i++) {
            fields.push({ text: keywords[i], weight: 0.5 })
        }

        return PinyinIndex.buildDocument(fields, {
            pinyinOnly: pinyinOnly
        })
    }

    function itemForEntry(entry, score) {
        const app = entry.app
        const subtitle = app.comment || app.genericName || app.execString || ""
        return {
            id: entry.id,
            name: app.name || entry.id,
            icon: app.icon || "application-x-executable",
            comment: subtitle,
            action: "launch:" + entry.id,
            categories: ["Pinyin App Search"],
            data: app,
            keywords: PinyinIndex.keywordsFromDocument(entry.document, 16),
            source: "Pinyin",
            badgeLabel: "Pinyin",
            primaryAction: {
                name: "Launch",
                icon: "open_in_new",
                action: "execute"
            },
            _preScored: score
        }
    }

    function appIdentifier(app) {
        return app ? (app.id || app.execString || app.exec || "") : ""
    }

    function resolveDesktopEntry(app) {
        if (!app)
            return null
        if (app.command)
            return app

        const appId = appIdentifier(app)
        if (!appId)
            return null
        if (typeof DesktopEntries === "undefined" || !DesktopEntries.heuristicLookup)
            return null
        return DesktopEntries.heuristicLookup(appId)
    }

    function usageBonus(app) {
        const ranking = AppUsageHistoryData.appUsageRanking || {}
        const appId = appIdentifier(app)
        const variants = [appId, appId.replace(".desktop", ""), app.id || ""]

        for (let i = 0; i < variants.length; i++) {
            const usage = ranking[variants[i]]
            if (!usage)
                continue
            return Math.min((usage.usageCount || 0) * 50, 2000)
        }
        return 0
    }

    function buildSignature(apps) {
        const parts = [
            apps.length,
            includeComments ? "comments" : "no-comments",
            pinyinOnly ? "pinyin-only" : "all-text"
        ]
        for (let i = 0; i < apps.length; i++) {
            const app = apps[i]
            parts.push([
                appIdentifier(app),
                app.name || "",
                app.genericName || "",
                includeComments ? (app.comment || "") : "",
                app.icon || ""
            ].join("|"))
        }
        return parts.join("\u001f")
    }
}
