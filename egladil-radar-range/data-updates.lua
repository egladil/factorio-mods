
for name,radar in pairs(data.raw['radar']) do
    if radar.max_distance_of_sector_revealed and radar.max_distance_of_sector_revealed > 1 then
        radar.max_distance_of_sector_revealed = radar.max_distance_of_sector_revealed * 2
        radar.max_distance_of_nearby_sector_revealed = (radar.max_distance_of_nearby_sector_revealed or 3) * 2
        log('Changed range of ' .. name .. ' to ' .. radar.max_distance_of_sector_revealed .. '/' .. radar.max_distance_of_nearby_sector_revealed)
    end
end
