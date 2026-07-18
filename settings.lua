data:extend({
    {
        type = "string-setting",
        name = "quality-promotion-anchor",
        setting_type = "runtime-per-user",
        default_value = "bottom-right",
        allowed_values = { "bottom-right", "top-right", "bottom-left" }
    },
    {
        type = "bool-setting",
        name = "quality-promotion-no-header",
        setting_type = "runtime-per-user",
        default_value = true
    },
    {
        type = "int-setting",
        name = "quality-promotion-widget-offset",
        setting_type = "runtime-per-user",
        default_value = 576
    },
    {
        type = "bool-setting",
        name = "quality-promotion-modify-tooltip",
        setting_type = "startup",
        default_value = true
    },
    {
        type = "int-setting",
        name = "quality-promotion-tooltip-id",
        setting_type = "startup",
        default_value = 31337
    }
})