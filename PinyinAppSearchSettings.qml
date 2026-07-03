import QtQuick
import qs.Common
import qs.Widgets
import qs.Modules.Plugins

PluginSettings {
    pluginId: "pinyinAppSearch"

    StringSetting {
        settingKey: "trigger"
        label: "Trigger"
        description: "Type this prefix in the launcher to search applications by Pinyin."
        placeholder: ";"
        defaultValue: ";"
    }

    SliderSetting {
        settingKey: "maxResults"
        label: "Maximum Results"
        description: "Limit how many application matches are shown."
        defaultValue: 10
        minimum: 1
        maximum: 30
    }

    ToggleSetting {
        settingKey: "includeComments"
        label: "Search Descriptions"
        description: "Include application descriptions and comments in the Pinyin index."
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "pinyinOnly"
        label: "Pinyin Only"
        description: "Only match generated Pinyin keys, excluding original English text from search."
        defaultValue: false
    }

    StyledText {
        width: parent.width
        text: "Examples: ; shezhi, ; sz, ; zhongduan, ; firefox"
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }
}
