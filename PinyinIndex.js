.pragma library

.import "PinyinProVendor.js" as PinyinProVendor

var _api = null

function _getApi() {
    if (_api)
        return _api

    if (typeof PinyinProVendor.pinyinPro !== "undefined") {
        _api = PinyinProVendor.pinyinPro
        return _api
    }

    if (typeof globalThis !== "undefined" && globalThis.pinyinPro) {
        _api = globalThis.pinyinPro
        return _api
    }

    if (typeof pinyinPro !== "undefined") {
        _api = pinyinPro
        return _api
    }

    return null
}

function normalizeText(text) {
    var result = (text || "")
        .toString()
        .toLowerCase()

    if (typeof result.normalize === "function")
        result = result.normalize("NFKD")

    return result
        .replace(/[\u0300-\u036f]/g, "")
        .replace(/ü/g, "v")
        .replace(/\s+/g, " ")
        .trim()
}

function compactText(text) {
    return normalizeText(text).replace(/[\s\-_./:;'"`~!@#$%^&*()[\]{}<>+\\|,?，。、《》【】（）！？：；“”‘’·]+/g, "")
}

function hasHan(text) {
    return /[\u3400-\u9fff\uf900-\ufaff]/.test(text || "")
}

function _unique(values) {
    var seen = {}
    var result = []
    for (var i = 0; i < values.length; i++) {
        var value = normalizeText(values[i])
        if (!value || seen[value])
            continue
        seen[value] = true
        result.push(value)
    }
    return result
}

function pinyinSyllables(text) {
    if (!text || !hasHan(text))
        return []

    var api = _getApi()
    if (!api || typeof api.pinyin !== "function")
        return []

    try {
        var result = api.pinyin(text, {
            toneType: "none",
            type: "array",
            nonZh: "removed",
            v: true,
            mode: "normal"
        })
        if (!Array.isArray(result))
            return []
        return result.map(function (s) {
            return normalizeText(s)
        }).filter(function (s) {
            return s.length > 0
        })
    } catch (e) {
        return []
    }
}

function buildFieldKeys(text, options) {
    options = options || {}
    var keys = []
    var pinyinOnly = !!options.pinyinOnly

    if (!pinyinOnly) {
        var normalized = normalizeText(text)
        var compact = compactText(text)

        if (normalized)
            keys.push(normalized)
        if (compact && compact !== normalized)
            keys.push(compact)
    }

    var syllables = pinyinSyllables(text)
    if (syllables.length > 0) {
        var spaced = syllables.join(" ")
        var joined = syllables.join("")
        var initials = syllables.map(function (s) {
            return s.charAt(0)
        }).join("")

        keys.push(spaced)
        keys.push(joined)
        keys.push(initials)
    }

    return _unique(keys)
}

function buildDocument(fields, options) {
    var weightedKeys = []
    for (var i = 0; i < fields.length; i++) {
        var field = fields[i]
        var keys = buildFieldKeys(field.text || "", options)
        for (var j = 0; j < keys.length; j++) {
            weightedKeys.push({
                key: keys[j],
                compact: compactText(keys[j]),
                weight: field.weight || 1
            })
        }
    }
    return weightedKeys
}

function scoreDocument(document, query) {
    var q = normalizeText(query)
    var compactQ = compactText(query)
    if (!q && !compactQ)
        return 0

    var best = 0
    for (var i = 0; i < document.length; i++) {
        var entry = document[i]
        var key = entry.key || ""
        var compact = entry.compact || key
        var weight = entry.weight || 1
        var score = 0

        if (key === q || compact === compactQ) {
            score = 10000
        } else if (key.startsWith(q) || compact.startsWith(compactQ)) {
            score = 6500
        } else if (_wordPrefixMatch(key, q)) {
            score = 5200
        } else if (compact.indexOf(compactQ) !== -1 || key.indexOf(q) !== -1) {
            score = 1800
        }

        if (score > 0)
            best = Math.max(best, Math.round(score * weight))
    }

    return best
}

function _wordPrefixMatch(text, query) {
    var words = normalizeText(text).split(/[\s\-_]+/).filter(function (w) {
        return w.length > 0
    })
    var queryWords = normalizeText(query).split(/[\s\-_]+/).filter(function (w) {
        return w.length > 0
    })

    if (queryWords.length === 0 || queryWords.length > words.length)
        return false

    for (var i = 0; i <= words.length - queryWords.length; i++) {
        var matched = true
        for (var j = 0; j < queryWords.length; j++) {
            if (!words[i + j].startsWith(queryWords[j])) {
                matched = false
                break
            }
        }
        if (matched)
            return true
    }
    return false
}

function keywordsFromDocument(document, limit) {
    var values = []
    var count = limit || 12
    for (var i = 0; i < document.length && values.length < count; i++) {
        var key = document[i].key
        if (key && values.indexOf(key) === -1)
            values.push(key)
        var compact = document[i].compact
        if (compact && values.indexOf(compact) === -1 && values.length < count)
            values.push(compact)
    }
    return values
}

function available() {
    var api = _getApi()
    return !!(api && typeof api.pinyin === "function")
}
