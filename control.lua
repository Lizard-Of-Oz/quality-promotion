shared                  = require("scripts.shared")
local machine_processor = require("scripts.machine_processor")
local module_detector   = require("scripts.module_detector")
local gui               = require("scripts.gui")
qa                      = require("scripts.quality_access")
local bootstrap         = require("scripts.bootstrap")
                          require("scripts.api")

local module_detector_on_tick   = module_detector.on_tick
local machine_processor_on_tick = machine_processor.on_tick
local gui_on_tick               = gui.on_tick

script.on_init(bootstrap.on_init)
script.on_configuration_changed(bootstrap.on_configuration_changed)
script.on_load(bootstrap.on_load)

script.on_event(defines.events.on_tick, function()
    module_detector_on_tick()
    machine_processor_on_tick()
    gui_on_tick()
end)

script.on_event(defines.events.on_gui_opened, gui.on_gui_opened)
script.on_event(defines.events.on_gui_closed, gui.on_gui_closed)
script.on_event(defines.events.on_player_left_game, gui.on_player_left_game)
script.on_event(defines.events.on_selected_entity_changed, gui.on_selected_entity_changed)

script.on_event(defines.events.on_script_trigger_effect, module_detector.on_script_trigger_effect)
script.on_event(defines.events.on_robot_built_entity, module_detector.on_entity_built)
script.on_event(defines.events.script_raised_built, module_detector.on_entity_built)
script.on_event(defines.events.on_space_platform_built_entity, module_detector.on_entity_built)
script.on_event(defines.events.on_undo_applied, module_detector.on_undo_redo_applied)
script.on_event(defines.events.on_redo_applied, module_detector.on_undo_redo_applied)
script.on_event(defines.events.on_pre_build, module_detector.on_pre_build)

script.on_event(defines.events.on_research_finished, qa.on_research_finished)
script.on_event(defines.events.on_force_created, qa.on_force_created)
script.on_event(defines.events.on_forces_merged, qa.on_forces_merged)
script.on_event(defines.events.on_force_reset, qa.refresh_unlocked_qualities)
script.on_nth_tick(60, qa.refresh_unlocked_qualities)

pcall(require, "scripts.xdebug")