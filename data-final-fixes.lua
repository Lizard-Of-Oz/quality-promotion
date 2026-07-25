local item_request_proxy = data.raw["item-request-proxy"]["item-request-proxy"]
local existing_effect = item_request_proxy.created_effect

item_request_proxy.created_effect = {
    type = "direct",
    action_delivery = {
        type = "instant",
        source_effects = {
            {
                type = "script",
                effect_id = "qp-proxy-created"
            }
        }
    }
}

if existing_effect then
    table.insert(item_request_proxy.created_effect.action_delivery.source_effects, {
        type = "nested-result",
        action = existing_effect
    })
end