local _, addon = ...

-- Each pair is the consumable item ID and its temporary enchant ID, lowest rank first.
addon.families = {
    { key = "Instant", {6947,323}, {6949,324}, {6950,325}, {8926,623}, {8927,624}, {8928,625} },
    { key = "Deadly", {2892,7}, {2893,8}, {8984,626}, {8985,627}, {20844,2630} },
    { key = "Crippling", {3775,22}, {3776,603} },
    { key = "Wound", {10918,703}, {10920,704}, {10921,705}, {10922,706} },
    { key = "Mind-numbing", {5237,35}, {6951,23}, {9186,643} },
    { key = "Occult", {226374,7542}, {234444,7651} },
    { key = "Atrophic", {217347,7256} },
    { key = "Numbing", {217346,7255} },
    { key = "Sebacious", {217345,7254} },
}

addon.enchants = {}
for _, family in ipairs(addon.families) do
    for _, rank in ipairs(family) do addon.enchants[rank[2]] = rank[1] end
end

-- GetItemCount's default scope is carried inventory. No bank or account storage.
function addon.ScanStock()
    local stock, totals, ranks = {}, {}, {}
    local level = UnitLevel("player")
    for _, family in ipairs(addon.families) do
        local total, complete = 0, true
        ranks[family.key] = {}
        for i = #family, 1, -1 do
            local id = family[i][1]
            local count = C_Item.GetItemCount(id)
            if count > 0 then
                local name, _, _, _, required = C_Item.GetItemInfo(id)
                if not name or not required then
                    complete = false
                elseif level >= required then
                    total = total + count
                    ranks[family.key][#ranks[family.key] + 1] = { id = id, count = count, name = name, rank = i }
                    if not stock[family.key] then
                        stock[family.key] = { id = id, count = count, name = name }
                    end
                end
            end
        end
        if complete then totals[family.key] = total end
    end
    return stock, totals, ranks
end
