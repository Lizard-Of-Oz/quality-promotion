local machine_processor = {}

local chain_probability_field_name = (script.active_mods["base"] >= "2.1") and "chain_probability" or "next_probability"

local machines_need_gui_refresh    = shared.machines_need_gui_refresh
local quality_module_types         = shared.quality_module_types
local unlocked_qualities           = shared.unlocked_qualities
local machines_with_quality        = shared.machines_with_quality

local scratch_filter = {
    type = shared.machine_types_accepting_quality_array
}

local function has_quality_modules(entity, quality_module_types)
    local module_inventory = entity.get_module_inventory()

    if module_inventory then
        for item_name in pairs(module_inventory.get_contents()) do
            if quality_module_types[item_name] then
                return true
            end
        end
    end

    return false
end

local function on_craft_complete(storage_record, our_unlocked_qualities, recipe_quality, initial_quality_bonus, craft_delta)
    local storage_record_qualities = storage_record[2]

    local enforced_quality = storage_record[6]
    if enforced_quality ~= nil then
        storage_record_qualities[enforced_quality] = (storage_record_qualities[enforced_quality] or 1) - 1
        storage_record[6] = nil
    end

    local chain_probability_field_name = chain_probability_field_name
    local i_quality_bonus = initial_quality_bonus
    local i_chain_probability = recipe_quality.next_probability
    local i_quality = recipe_quality.next

    while i_quality do
        local quality_name = i_quality.name
        if not our_unlocked_qualities[quality_name] then
            return
        end

        -- First we use chain_probability obtained while processing the upstream quality
        --to calculate by how much the quality promotion progress bar should advance for the _current_ quality
        i_quality_bonus = i_quality_bonus * i_chain_probability

        --And now we read chain_probability from _this_ to _next_ quality
        i_chain_probability = i_quality[chain_probability_field_name]

        i_quality = i_quality.next
        if not i_quality or not our_unlocked_qualities[i_quality.name] then
            i_chain_probability = 0
        end

        -- The current value in quality_bonus has the combined promotion bonus of _all_ qualities
        --downstream from the current one. We need to subtract progress meant for the current quality specifically.
        local currentquality_bonus = i_quality_bonus - i_quality_bonus * i_chain_probability

        -- If promotion per craft is >=100% for the current quality, just set the progress to 100%
        --otherwise, add the quality promotion progress for the current quality
        local currentquality_promotion_progress = 1
        if currentquality_bonus < 1 then
            currentquality_promotion_progress = (storage_record_qualities[quality_name] or 0) + currentquality_bonus * craft_delta
        end
        storage_record_qualities[quality_name] = currentquality_promotion_progress

        -- The game provides a convenient way to enforce the craft output quality,
        --but it has to be done _before_ the craft is complete,
        --and since this function runs _after_ craft completion, the quality enforcement has to look 1 craft ahead
        if currentquality_promotion_progress + currentquality_bonus >= 1 then
            storage_record[6] = quality_name
        end
    end
end

function machine_processor.on_tick()
    local machines_with_quality_flattened = machines_with_quality
    local quality_module_types = quality_module_types
    local potential_quality_machines = storage.potential_quality_machines
    local game_tick = game.tick

    for force_index, our_machines_with_quality in next, storage.machines_with_quality_per_force do
        local our_unlocked_qualities = unlocked_qualities[force_index]

        for unit_number, storage_record in next, our_machines_with_quality do
            local machine_entity = storage_record[1]

            if not machine_entity or not machine_entity.valid then
                our_machines_with_quality[unit_number] = nil
                machines_with_quality_flattened[unit_number] = nil

                -- If this machine was replaced by an upgrade, transfer Quality Promotion progress
                local surface = game.get_surface(storage_record[8])
                if surface then
                    scratch_filter.position = storage_record[9]
                    local replacement_machine = surface.find_entities_filtered(scratch_filter)[1]
                    if replacement_machine then
                        local replacement_record = our_machines_with_quality[replacement_machine.unit_number]
                        if replacement_record then
                            replacement_record[2] = storage_record[2]
                            replacement_record[3] = storage_record[3]
                            replacement_record[4] = storage_record[4]
                            replacement_record[6] = storage_record[6]
                        end
                    end
                end

                goto continue
            end

            local products_finished = machine_entity.products_finished

            -- We don't need to evaluate most of the logic until we craft the next item
            --(or until we open the machine's ui but that's handled in gui.lua)
            if products_finished == storage_record[5] then
                local result_quality = storage_record[6] or storage_record[4]
                if result_quality then
                    machine_entity.result_quality = result_quality
                end
                goto continue
            end

            -- Grace period: if the machine has no Quality modules (and not gaining Quality in any other way)
            --then create a 5-minute timer. If 5 minutes later we still have no Quality, unregister the machine.
            --Yes, we're leaking a variable per machine. Oh well /shrug
            local quality_bonus = machine_entity.effects.quality
            if not quality_bonus and not has_quality_modules(machine_entity, quality_module_types) then
                if (storage_record[7] or 0) < game_tick then
                    storage_record[7] = game_tick + 18000
                elseif storage_record[7] == game_tick then
                    our_machines_with_quality[unit_number] = nil
                    machines_with_quality_flattened[unit_number] = nil
                    potential_quality_machines[unit_number] = machine_entity
                end
                goto continue
            end

            local recipe, recipe_quality = machine_entity.get_recipe()
            if not recipe then
                goto continue
            end

            -- If the recipe of the new craft doesn't match the previous recipe, it means we changed the recipe
            --and the quality progress should be reset
            if storage_record[3] ~= recipe.name or storage_record[4] ~= recipe_quality.name then
                storage_record[2] = {}
                storage_record[3] = recipe.name
                storage_record[4] = recipe_quality.name
                storage_record[6] = nil
                machines_need_gui_refresh[unit_number] = true
            end
            local craft_delta = products_finished - storage_record[5]
            storage_record[5] = products_finished
            on_craft_complete(storage_record, our_unlocked_qualities, recipe_quality, quality_bonus or 0, craft_delta)

            ::continue::
        end
    end
end

return machine_processor