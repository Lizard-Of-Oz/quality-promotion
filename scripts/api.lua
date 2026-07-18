local function mark_quality_machine(machine_entity)
    if machine_entity and machine_entity.valid then
        storage.potential_quality_machines[machine_entity.unit_number] = machine_entity
    end
end

remote.add_interface("quality_promotion", {
    mark_quality_machine = mark_quality_machine
})