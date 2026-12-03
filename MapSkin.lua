local addonName, atlas = ...
local root = "Interface\\AddOns\\" .. addonName .. "\\Media\\Skin\\"
local edges = { 0, 0.25, 0.75, 1 }
local offsets = { 0, 7, -7, 0 }

function atlas.SkinFrame(frame, style)
    if frame.mapSkinStyle == style then return end
    if not frame.mapSkin then
        frame.mapSkin = {}
        for row = 1, 3 do
            for column = 1, 3 do
                local tile = frame:CreateTexture(nil, "BACKGROUND")
                local left = column == 3 and "RIGHT" or "LEFT"
                local right = column == 1 and "LEFT" or "RIGHT"
                local top = row == 3 and "BOTTOM" or "TOP"
                local bottom = row == 1 and "TOP" or "BOTTOM"
                tile:SetPoint("TOPLEFT", frame, top .. left, offsets[column], -offsets[row])
                tile:SetPoint("BOTTOMRIGHT", frame, bottom .. right, offsets[column + 1], -offsets[row + 1])
                tile:SetTexCoord(edges[column], edges[column + 1], edges[row], edges[row + 1])
                frame.mapSkin[#frame.mapSkin + 1] = tile
            end
        end
    end
    for _, tile in ipairs(frame.mapSkin) do tile:SetTexture(root .. style .. ".tga") end
    frame.mapSkinStyle = style
end
