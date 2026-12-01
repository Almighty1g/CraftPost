-- CraftPost tooltip line: hover a recipe item ("Formula: Enchant Boots - Agility") or a crafted item
-- and see which of your characters know it.
local _, ns = ...

local PREFIXES = { "Formula: ", "Pattern: ", "Plans: ", "Recipe: ", "Schematic: ", "Manual: ", "Design: ", "Technique: " }

-- returns a tooltip line (text, r, g, b) or nil
function ns.tooltipLine(itemName)
  if type(itemName) ~= "string" or itemName == "" then return end
  local name, isRecipeItem = itemName, false
  for _, p in ipairs(PREFIXES) do
    if itemName:sub(1, #p) == p then name, isRecipeItem = itemName:sub(#p + 1), true; break end
  end
  local hits = ns.recipeIndex()[name:lower()]
  if hits then
    local who, seen = {}, {}
    for _, h in ipairs(hits) do
      local n = ns.splitKey(h.char)
      if not seen[n] then seen[n] = true; table.insert(who, n) end
    end
    local verb = isRecipeItem and "Known by " or "Can craft: "
    return "CraftPost: " .. verb .. table.concat(who, ", "), 0.2, 1, 0.6
  elseif isRecipeItem then
    return "CraftPost: not learned by your characters", 1, 0.4, 0.4
  end
end

local function addLine(tt)
  if not tt or not tt.GetItem then return end
  local ok, name = pcall(tt.GetItem, tt)
  if not ok then return end
  local text, r, g, b = ns.tooltipLine(name)
  if text then
    tt:AddLine(text, r, g, b)
    if tt.Show then tt:Show() end
  end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt) addLine(tt) end)
else
  for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
    if tt and tt.HookScript then pcall(tt.HookScript, tt, "OnTooltipSetItem", addLine) end
  end
end
