local Rig = require("./golem_rig")
local Maps = require("./land_maps")
local C = Rig.Loader.Require("src/shared/Config/CityConfig.luau")
local G = Rig.Loader.Require("src/shared/Grid.luau")
local s, p = Maps.State(G, C, Maps.Full)
print(#s.Buildings) for _, x in p do print(x) end
local n = {}
for _, b in s.Buildings do n[b.Grid] = (n[b.Grid] or 0) + 1 end
for k, v in n do print(k, v) end
for _, id in {"Chest","Crown"} do local g = G.Of(id)
local own = G.Owner(id, s.Buildings)
for r = 1, g.Rows do local row = if id=="Chest" then g.Rows+1-r else r
 local t = "" for c = 1, g.Columns do local k = G.Cell(id,c,row) local ch = s.Land[id].Cells:sub(k,k) t ..= if own[k] then own[k].Kind:sub(1,1) elseif ch == "1" then " " else ch end print(t) end end
