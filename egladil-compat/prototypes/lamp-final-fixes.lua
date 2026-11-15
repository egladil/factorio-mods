
if mods["rd-antidark"] then
	data.raw['lamp']['ad-area-light'].fast_replaceable_group = data.raw.lamp["small-lamp"].fast_replaceable_group
	data.raw['lamp']['ad-solar-light'].fast_replaceable_group = data.raw.lamp["small-lamp"].fast_replaceable_group
end

if mods["compaktcircuit"] then
	data.raw['lamp']['compaktcircuit-display'].fast_replaceable_group = data.raw.lamp["small-lamp"].fast_replaceable_group
end

if mods["SchallCircuitScaling"] then
	data.raw['lamp']['small-lamp-CS-1'].next_upgrade = nil
	data.raw['lamp']['small-lamp-CS-2'].next_upgrade = nil
	data.raw['lamp']['small-lamp-CS-3'].next_upgrade = nil
end
