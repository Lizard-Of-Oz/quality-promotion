local shared = {}

shared.machines_with_quality = {}
shared.machines_need_gui_refresh = {}
shared.unlocked_qualities = {}

shared.machine_types_accepting_quality = {
    ["assembling-machine"] = defines.relative_gui_type.assembling_machine_gui,
    ["furnace"]            = defines.relative_gui_type.furnace_gui
}

shared.machine_types_accepting_quality_array = {
    "assembling-machine",
    "furnace"
}

-- Quality Colors
local preset_quality_colors = {}
for quality_name, quality in pairs(prototypes.quality) do
    preset_quality_colors[quality_name] = quality.color
end

preset_quality_colors.uncommon  = { 62, 236, 87 }
preset_quality_colors.rare      = { 36, 149, 255 }
preset_quality_colors.epic      = { 196, 0, 255 }
preset_quality_colors.legendary = { 255, 149, 0 }

if script.active_mods["Inverted-Quality"] then
    preset_quality_colors.shoddy    = { 245, 241, 69 }
    preset_quality_colors.defective = { 234, 137, 46 }
    preset_quality_colors.broken    = { 206, 44, 45 }
end

shared.preset_quality_colors = preset_quality_colors

-- Modules that modify quality
local quality_module_types = {}
for prototype_name, prototype in pairs(prototypes.item) do
    if prototype.type == "module" then
        local effects = prototype.module_effects
        if effects and effects.quality and effects.quality > 0 then
            quality_module_types[prototype_name] = true
        end
    end
end
shared.quality_module_types = quality_module_types

function print_warning(message)
    game.print(debug.traceback(string.format(
        "[img=virtual-signal/signal-alert][Quality Promotion][img=virtual-signal/signal-alert][color=yellow]%s.\nPlease report this occurrence to the mod developer. Shouldn't break anything.[/color]",
        message), 2))
end

return shared