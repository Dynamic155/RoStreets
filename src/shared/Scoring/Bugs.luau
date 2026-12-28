--!strict
-- What a bug report is made of. The form, the server and the admins' list agree on this.
return {
	list = { "Driving", "Crash or reset", "Looks", "Multiplayer", "Cash or shop", "Something else" },
	-- What the device sends along by itself.
	facts = { "car", "run", "at", "road", "speed", "damage", "device", "fps", "memory", "screen" },
	LEAST = 8, -- characters
	MOST = 300,
}
