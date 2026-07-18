local qa = {}

local function refresh_unlocked_qualities()
    local shared_q = shared.unlocked_qualities
    local storage_q = storage.unlocked_qualities
    local quality_prototypes = prototypes.quality

    for _, force in pairs(game.forces) do
        local qualities = {}
        local force_index = force.index
        shared_q[force_index] = qualities
        storage_q[force_index] = qualities

        for quality_name, _ in pairs(quality_prototypes) do
            local is_normal = quality_name == "normal"
            if is_normal or force.is_quality_unlocked(quality_name) then
                qualities[quality_name] = true
            end
        end
    end
end

function qa.on_force_created(event)
    if not storage.machines_with_quality_per_force[event.force.index] then
        storage.machines_with_quality_per_force[event.force.index] = {}
    else
        print_warning("Attempted to register a force twice")
        game.print(serpent.block(event))
    end
    refresh_unlocked_qualities()
end

function qa.on_forces_merged(event)
    local source_table = storage.machines_with_quality_per_force[event.source_index]
    local destination_table = storage.machines_with_quality_per_force[event.destination.index]

    for unit_number, storage_record in pairs(source_table) do
        destination_table[unit_number] = storage_record
    end
    storage.machines_with_quality_per_force[event.source_index] = nil

    refresh_unlocked_qualities()
end

function qa.on_research_finished(event)
    for _, effect in pairs(event.research.prototype.effects) do
        if effect.type == "unlock-quality" then
            refresh_unlocked_qualities()
            return
        end
    end
end

qa.refresh_unlocked_qualities = refresh_unlocked_qualities

return qa