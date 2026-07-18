local module_detector = {}

local machine_types_accepting_quality       = shared.machine_types_accepting_quality
local machine_types_accepting_quality_array = shared.machine_types_accepting_quality_array
local quality_module_types                  = shared.quality_module_types
local machines_with_quality                 = shared.machines_with_quality
local machines_need_gui_refresh             = shared.machines_need_gui_refresh

local function has_quality_modules(entity)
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

local function try_register_machine(unit_number, machine_entity)
    -- todo debug check that will be deleted a few releases later
    if not machine_types_accepting_quality[machine_entity.type] then
        print_warning("Attempted to register machine that can't do quality")
        game.print(serpent.block(machine_entity))
        return false
    end

    if machine_entity.effects.quality or has_quality_modules(machine_entity) then
        local recipe, recipe_quality = machine_entity.get_recipe()
        local storage_record = {
            machine_entity,
            {},
            recipe and recipe.name or nil,
            recipe_quality and recipe_quality.name or nil,
            machine_entity.products_finished,
        }
        storage.machines_with_quality_per_force[machine_entity.force_index][unit_number] = storage_record
        machines_with_quality[unit_number] = storage_record
        machines_need_gui_refresh[unit_number] = true
        return true
    end

    return false
end

local function request_proxy_has_quality_modules(proxy_target, insert_plans)
    local module_inventory = proxy_target.get_module_inventory()
    if not module_inventory then
        return false
    end

    local module_inventory_index = module_inventory.index
    for i = 1, #insert_plans do
        local insert_plan = insert_plans[i]
        if quality_module_types[insert_plan.id.name] then
            local items = insert_plan.items
            local in_inventory = items and items.in_inventory
            if in_inventory then
                for j = 1, #in_inventory do
                    if in_inventory[j].inventory == module_inventory_index then
                        return true
                    end
                end
            end
        end
    end

    return false
end

function module_detector.on_tick()
    local potential_quality_machines = storage.potential_quality_machines

    local new_item_request_proxies = storage.new_item_request_proxies
    local len = #new_item_request_proxies
    if len > 0 then
        for i = len, 1, -1 do
            local request_proxy = new_item_request_proxies[i]
            new_item_request_proxies[i] = nil
            if request_proxy.valid then
                local proxy_target = request_proxy.proxy_target
                if proxy_target and proxy_target.valid and machine_types_accepting_quality[proxy_target.type] then
                    if request_proxy_has_quality_modules(proxy_target, request_proxy.insert_plan) then
                        potential_quality_machines[proxy_target.unit_number] = proxy_target
                    end
                end
            end
        end
    end

    local check_positions_next_tick = storage.check_positions_next_tick
    len = #check_positions_next_tick
    if len > 0 then
        for i = len, 1, -1 do
            local entry = check_positions_next_tick[i]
            check_positions_next_tick[i] = nil
            local surface = entry[1]
            if surface and surface.valid then
                local entities = surface.find_entities_filtered {
                    position = entry[2],
                    type = machine_types_accepting_quality_array
                }
                for j = 1, #entities do
                    local machine_entity = entities[j]
                    potential_quality_machines[machine_entity.unit_number] = machine_entity
                end
            end
        end
    end

    for unit_number, machine_entity in next, potential_quality_machines do
        if not machine_entity.valid
        or machines_with_quality[unit_number]
        or try_register_machine(unit_number, machine_entity)
        or not machine_entity.item_request_proxy then
            potential_quality_machines[unit_number] = nil
        end
    end
end

function module_detector.on_script_trigger_effect(event)
    if event.effect_id ~= "qp-proxy-created" then
        return
    end

    local target = event.target_entity
    if target and target.valid then
        local proxies = storage.new_item_request_proxies
        proxies[#proxies + 1] = target
    end
end

function module_detector.on_undo_redo_applied(event)
    local actions = event.actions

    for i = 1, #actions do
        local action = actions[i]
        if action.type ~= "upgraded-modules" then
            goto continue
        end

        local insert_plans = action.modules_before
        if not insert_plans then
            goto continue
        end

        for j = 1, #insert_plans do
            local insert_plan = insert_plans[j]
            if quality_module_types[insert_plan.id.name] then
                local surface = game.surfaces[action.surface_index]
                if surface then
                    local target_info = action.target
                    local machine_entity = surface.find_entity(target_info.name, target_info.position)
                    if machine_entity and machine_types_accepting_quality[machine_entity.type] then
                        storage.potential_quality_machines[machine_entity.unit_number] = machine_entity
                    end
                end
            end
        end

        ::continue::
    end
end

function module_detector.on_entity_built(event)
    local machine_entity = event.entity
    if machine_entity and machine_types_accepting_quality[machine_entity.type] then
        storage.potential_quality_machines[machine_entity.unit_number] = machine_entity
    end
end

function module_detector.on_robot_built_entity(event)
    local player = game.get_player(event.player_index)
    local check_positions_next_tick = storage.check_positions_next_tick
    check_positions_next_tick[#check_positions_next_tick + 1] = { player.surface, event.position }
end

-- on_pre_build is the only way (without on_ticking every request proxy) to catch when a player
--pastes ghost modules on top of a building that already has a request proxy
function module_detector.on_pre_build(event)
    local player = game.get_player(event.player_index)
    local check_positions_next_tick = storage.check_positions_next_tick
    check_positions_next_tick[#check_positions_next_tick + 1] = { player.surface, event.position }
end

return module_detector