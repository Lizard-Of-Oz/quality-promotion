local gui = {}

local modify_hover_tooltip         = settings.startup["quality-promotion-modify-tooltip"].value
local magic_tooltip_value          = settings.startup["quality-promotion-tooltip-id"].value
local frame_caption                = { "quality-promotion.quality-progress-frame-title", { "mod-name.quality" } }
local chain_probability_field_name = "chain_probability"

if script.active_mods["base"] < "2.1" then
    modify_hover_tooltip           = false
    chain_probability_field_name   = "next_probability"
end

if script.active_mods["Inverted-Quality"] then
    frame_caption = { "quality-promotion.degradation-progress-frame-title" }
end

local preset_quality_colors           = shared.preset_quality_colors
local machine_types_accepting_quality = shared.machine_types_accepting_quality
local machines_with_quality           = shared.machines_with_quality
local machines_need_gui_refresh       = shared.machines_need_gui_refresh
local unlocked_qualities              = shared.unlocked_qualities

local format_number  = require("util").format_number
local math_ceil      = math.ceil
local math_floor     = math.floor
local string_format  = string.format

local scratch_table  = {}
local scratch_table2 = {}
local scratch_table3 = {}

local function progress_to_text(progress)
    if progress < 0.1 then
        return string_format("%0.2f%%", math_floor(progress * 10000) / 100)
    elseif progress < 1 then
        return string_format("%0.1f%%", math_floor(progress * 1000) / 10)
    else
        return "100%"
    end
end

local function create_quality_panel(player, machine_entity, recipe_quality)
    local gui_relative = player.gui.relative
    local existing_panel = gui_relative.quality_progress
    if existing_panel then
        print_warning("Attempted to create Quality Promotion panel while already having one")
        existing_panel.destroy()
    end

    local i_quality = recipe_quality.next
    if not i_quality then
        return
    end

    local our_unlocked_qualities = unlocked_qualities[machine_entity.force_index]
    local qualities = scratch_table
    local qualities_count = 0
    while i_quality and our_unlocked_qualities[i_quality.name] do
        qualities_count = qualities_count + 1
        qualities[qualities_count] = i_quality
        i_quality = i_quality.next
    end

    local player_settings = settings.get_player_settings(player)
    local anchor = player_settings["quality-promotion-anchor"].value
    local no_header = player_settings["quality-promotion-no-header"].value

    -- Frame
    local quality_progress_frame = gui_relative.add {
        type = "frame",
        name = "quality_progress",
        direction = "vertical",
        anchor = {
            gui = machine_types_accepting_quality[machine_entity.type],
            position = anchor == "top-right" and defines.relative_gui_position.right or defines.relative_gui_position.bottom
        }
    }

    local style = quality_progress_frame.style
    local use_scrolling = qualities_count > 13
    style.width = use_scrolling and 316 or 308

    if no_header then
        style.top_padding = 9
    else
        quality_progress_frame.caption = frame_caption
    end

    if anchor == "bottom-right" then
        local offset = player_settings["quality-promotion-widget-offset"].value
        style.left_margin = use_scrolling and (offset - 8) or offset
    end

    -- Scroll Pane
    local scroll_pane = quality_progress_frame.add {
        type = "scroll-pane",
        name = "scroll_pane",
        direction = "vertical",
        vertical_scroll_policy = "auto-and-reserve-space",
        horizontal_scroll_policy = "never"
    }
    style = scroll_pane.style
    style.maximal_height = 330
    style.padding = 6

    -- Individual Qualities
    local preset_quality_colors = preset_quality_colors
    for i = 1, qualities_count do
        local quality = qualities[i]
        local name = quality.name

        local row = scroll_pane.add {
            type = "flow",
            name = name,
            direction = "horizontal"
        }

        row.add {
            type = "label",
            ignored_by_interaction = true,
            caption = "[quality=" .. name .. "]"
        }

        local progressbar = row.add {
            type = "progressbar",
            name = "progressbar",
            ignored_by_interaction = true,
            value = 0
        }
        style = progressbar.style
        style.color = preset_quality_colors[name]
        style.top_margin = 6
        style.height = 10
        style.top_padding = 0

        local label = row.add {
            type = "label",
            name = "label",
            ignored_by_interaction = true,
            caption = "0.00%"
        }
        style = label.style
        style.top_padding = -1
        style.left_padding = 3
    end
end

local function destroy_quality_panel(player)
    local quality_progress_frame = player.gui.relative.quality_progress
    if quality_progress_frame then
        quality_progress_frame.destroy()
    end
end

-- A modified version of machine_processor.lua#on_craft_complete
local function displayed_qualities(machine_entity, qualities, out_display_result)
    local result_count = 0

    local _, recipe_quality = machine_entity.get_recipe()
    if not recipe_quality then
        if machine_entity.type == "furnace" then
            local prev_recipe = machine_entity.previous_recipe
            if not prev_recipe then
                return 0
            end
            recipe_quality = prev_recipe.quality
        else
            return 0
        end
    end

    if not machines_with_quality[machine_entity.unit_number] then
        print_warning("Storage Record was nil in the flattened table, but not nil in per-force table")
        game.print(serpent.block(machine_entity))
        return 0
    end

    local our_unlocked_qualities = unlocked_qualities[machine_entity.force_index]
    local crafting_output_stuck = machine_entity.crafting_progress == 1

    local i_quality_bonus = machine_entity.effects.quality or 0
    local i_chain_probability = recipe_quality.next_probability
    local i_quality = recipe_quality.next

    while i_quality do
        local i_quality_name = i_quality.name
        if not our_unlocked_qualities[i_quality_name] then
            return result_count
        end

        i_quality_bonus = i_quality_bonus * i_chain_probability
        i_chain_probability = i_quality[chain_probability_field_name]
        i_quality = i_quality.next
        if not i_quality or not our_unlocked_qualities[i_quality.name] then
            i_chain_probability = 0
        end

        local currentquality_bonus = i_quality_bonus - i_quality_bonus * i_chain_probability
        local currentquality_promotion_progress = qualities[i_quality_name] or 0
        if crafting_output_stuck then
            currentquality_promotion_progress = currentquality_promotion_progress + currentquality_bonus
        end

        result_count = result_count + 3
        out_display_result[result_count - 2] = i_quality_name
        out_display_result[result_count - 1] = currentquality_promotion_progress
        out_display_result[result_count] = currentquality_bonus
    end

    return result_count
end

local function hover_tooltip_quality_progress(selected_machine, qualities, out_display_result)
    local display_result_len = displayed_qualities(selected_machine, qualities, out_display_result)
    if display_result_len == 0 then
        return
    end

    local keys = scratch_table2
    local values = scratch_table3
    local entryCount = 1

    keys[1] = ""
    values[1] = ""

    for i = 1, display_result_len, 3 do
        entryCount = entryCount + 1

        local quality = out_display_result[i]
        local progress = out_display_result[i + 1]

        keys[entryCount] = "[quality=" .. quality .. "]"
        values[entryCount] = progress_to_text(progress)

        entryCount = entryCount + 1
        keys[entryCount] = ":\n"
        values[entryCount] = "\n"
    end
    keys[entryCount] = nil
    values[entryCount] = nil

    selected_machine.set_tooltip_field {
        id = magic_tooltip_value,
        name = keys,
        value = values,
        order = 76
    }
end

-- To gain performance, we sacrifice code cleanness by merging several responsibilities in one function:
-- - Marking hovered and opened machines for checking the Quality production
-- - Displaying Quality Progress on the Entity Tooptip
-- - Handling the opened machine GUI panel
function gui.on_tick()
    local players = game.connected_players
    local machines_with_quality = machines_with_quality
    local current_open_entities = storage.current_open_entities
    local out_display_result = scratch_table

    for i = 1, #players do
        local player = players[i]

        local selected_machine = player.selected
        if selected_machine and machine_types_accepting_quality[selected_machine.type] then
            local unit_number = selected_machine.unit_number
            storage.potential_quality_machines[unit_number] = selected_machine

            if modify_hover_tooltip then
                local storage_record = machines_with_quality[unit_number]
                if storage_record then
                    hover_tooltip_quality_progress(selected_machine, storage_record[2],  out_display_result)
                end
            end
        end

        -- Now we handle the _opened_ machine
        local player_index = player.index
        local open_machine = current_open_entities[player_index]
        if not open_machine then
            goto continue
        end

        -- Apparently on_gui_closed doesn't fire if the machine was destroyed, deconstructed,
        --or if the player moved away from it, despite the gui closing
        if not open_machine.valid or player.opened ~= open_machine then
            current_open_entities[player_index] = nil
            destroy_quality_panel(player)
            goto continue
        end

        local unit_number = open_machine.unit_number
        local storage_record = machines_with_quality[unit_number]
        if not storage_record then
            if machine_types_accepting_quality[open_machine.type] then
                storage.potential_quality_machines[unit_number] = open_machine
            end
            goto continue
        end

        if machines_need_gui_refresh[unit_number] then
            destroy_quality_panel(player)
            local _, recipe_quality = open_machine.get_recipe()
            if recipe_quality then
                create_quality_panel(player, open_machine, recipe_quality)
            end
        end

        local quality_progress_frame = player.gui.relative.quality_progress
        if not quality_progress_frame then
            if open_machine.get_recipe() and #unlocked_qualities[open_machine.force_index] > 1 then
                print_warning("No Quality Promotion panel was available on a machine with Quality")
                game.print(serpent.block(open_machine))
                game.print(serpent.block(open_machine.get_recipe()))
                game.print(serpent.block(unlocked_qualities[open_machine.force_index]))
            end
            goto continue
        end

        local scroll_pane = quality_progress_frame.scroll_pane
        local display_result_len = displayed_qualities(open_machine, storage_record[2], out_display_result)

        for j = 1, display_result_len, 3 do
            local quality_name = out_display_result[j]
            local progress = out_display_result[j + 1]
            local step = out_display_result[j + 2]

            local row_flow = scroll_pane[quality_name]
            if row_flow then
                row_flow.progressbar.value = progress
                row_flow.label.caption = progress_to_text(progress)
                row_flow.tooltip = {
                    "quality-promotion.quality-progress-tooltip",
                    quality_name,
                    { "quality-name." .. quality_name },
                    string_format("%g", progress * 100),
                    string_format("%g", step * 100),
                    format_number(math_ceil((1 - progress) / step) + 0),
                    format_number(math_ceil(100 / step) / 100)
                }
            end
        end

        ::continue::
    end
    for key in next, machines_need_gui_refresh do
        machines_need_gui_refresh[key] = nil
    end
end

function gui.on_gui_opened(event)
    local machine_entity = event.entity
    if not machine_entity then
        return
    end

    local machine_type = machine_entity.type
    if not machine_types_accepting_quality[machine_type] then
        return
    end

    local player_index = event.player_index
    storage.current_open_entities[player_index] = machine_entity

    local storage_record = machines_with_quality[machine_entity.unit_number]
    if not storage_record then
        return
    end

    local recipe, recipe_quality = machine_entity.get_recipe()
    if not recipe then
        -- Recyclers' recipe is nil during idling
        if machine_type == "furnace" then
            local prev_recipe = machine_entity.previous_recipe
            if not prev_recipe then
                return
            end
            recipe = prev_recipe.name
            recipe_quality = prev_recipe.quality
        else
            return
        end
    end

    -- Since machine_processor.lua doesn't check the recipe change until the next craft has been completed,
    --we need to catch the case when a recipe changes and the player opens the gui before the next craft
    if storage_record[3] ~= recipe.name or storage_record[4] ~= recipe_quality.name then
        storage_record[2] = {}
        storage_record[3] = recipe.name
        storage_record[4] = recipe_quality.name
        storage_record[6] = nil
    end

    if recipe_quality then
        create_quality_panel(game.get_player(player_index), machine_entity, recipe_quality)
    end
end

function gui.on_gui_closed(event)
    local player_index = event.player_index
    local current_open_entities = storage.current_open_entities
    local machine_entity = current_open_entities[player_index]
    if machine_entity then
        current_open_entities[player_index] = nil
        if machine_entity.valid then
            local unit_number = machine_entity.unit_number
            if machines_with_quality[unit_number] then
                destroy_quality_panel(game.get_player(player_index))
            elseif machine_types_accepting_quality[machine_entity.type] then
                storage.potential_quality_machines[unit_number] = machine_entity
            end
        end
    end
end

function gui.on_player_left_game(event)
    storage.current_open_entities[event.player_index] = nil
end

function gui.on_selected_entity_changed(event)
    local machine_entity = event.last_entity
    if machine_entity and machine_types_accepting_quality[machine_entity.type] then
        local unit_number = machine_entity.unit_number
        storage.potential_quality_machines[unit_number] = machine_entity
        if modify_hover_tooltip and machines_with_quality[unit_number] then
            machine_entity.clear_tooltip_field(magic_tooltip_value)
        end
    end
end

return gui