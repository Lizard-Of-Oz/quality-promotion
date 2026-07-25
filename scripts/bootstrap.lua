local bootstrap = {}

-- If we've just added this mod to a pre-existing save,
--or if we've changed mod configuration, which might've resulted in new qualities or modules,
--mark all machines that accept quality modules for a check on whether
--they DO have quality modules, or item requests for them.
--If they don't (and most won't), they will get removed from the collection on the next tick.
local function collect_potential_machines()
    local machine_filter = { type = shared.machine_types_accepting_quality_array }
    for _, surface in pairs(game.surfaces) do
        local machines = surface.find_entities_filtered(machine_filter)
        for i = 1, #machines do
            local machine_entity = machines[i]
            storage.potential_quality_machines[machine_entity.unit_number] = machine_entity
        end
    end
end

function bootstrap.on_init()
    storage.new_item_request_proxies = {}
    storage.machines_with_quality_per_force = {}
    storage.potential_quality_machines = {}
    storage.check_positions_next_tick = {}
    storage.unlocked_qualities = {}
    storage.current_open_entities = {}

    for _, force in pairs(game.forces) do
        storage.machines_with_quality_per_force[force.index] = {}
        storage.unlocked_qualities[force.index] = {}
    end

    collect_potential_machines()
    qa.refresh_unlocked_qualities()
end

function bootstrap.on_configuration_changed()
    local missing_qualities = {}
    local prototypes_quality = prototypes.quality
    local normal_quality = prototypes_quality["normal"]

    for _, our_machines_with_quality in next, storage.machines_with_quality_per_force do
        for _, storage_record in next, our_machines_with_quality do
            if storage_record[4] and not prototypes_quality[storage_record[4]] then
                missing_qualities[storage_record[4]] = true
                storage_record[4] = normal_quality
            end
            if storage_record[6] and not prototypes_quality[storage_record[6]] then
                missing_qualities[storage_record[6]] = true
                storage_record[6] = normal_quality
            end

            local machine_entity = storage_record[1]
            if machine_entity and machine_entity.valid then
                storage_record[8] = machine_entity.surface.index
                storage_record[9] = machine_entity.position
            end
        end
    end

    if table_size(missing_qualities) > 0 then
        game.print(
        "[img=virtual-signal/signal-alert][Quality Promotion][img=virtual-signal/signal-alert][color=yellow]Missing Qualities detected, failsafe applied[/color]")
        for quality_name, _ in pairs(missing_qualities) do
            game.print(quality_name)
        end
    end

    collect_potential_machines()
    qa.refresh_unlocked_qualities()
end

function bootstrap.on_load()
    for key, value in next, storage.unlocked_qualities do
        shared.unlocked_qualities[key] = value
    end

    local machines_with_quality_flattened = shared.machines_with_quality
    for _, our_machines_with_quality in next, storage.machines_with_quality_per_force do
        for unit_number, storage_record in next, our_machines_with_quality do
            local machine_entity = storage_record[1]
            if machine_entity and machine_entity.valid then
                machines_with_quality_flattened[unit_number] = storage_record
            end
        end
    end
end

return bootstrap