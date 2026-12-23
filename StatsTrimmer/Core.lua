-- Startup: loads the saved settings once the client has read them, then sets up the entry points
local addonName, ns = ...

local function InitCharacter(allowNameOnly)
	local charKey = ns.GetCharacterKey(UnitName("player"), GetRealmName(), allowNameOnly)
	if not charKey then
		return false
	end
	ns.charDb = ns.LoadCharacterSettings(StatsTrimmerDB, charKey)
	return true
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, event, name)
	if event == "ADDON_LOADED" then
		if name ~= addonName then
			return
		end
		StatsTrimmerDB = ns.LoadSettings(StatsTrimmerDB)
		ns.db = StatsTrimmerDB
		if not InitCharacter(false) then
			self:RegisterEvent("PLAYER_LOGIN")
		end

		ns.UpdateMinimapButtonPosition()
		ns.UpdateMinimapButtonVisibility()
		ns.RegisterSettingsCategory()
		self:UnregisterEvent(event)
	elseif event == "PLAYER_LOGIN" then
		if InitCharacter(true) then
			ns.RefreshTooltips()
		end
		self:UnregisterEvent(event)
	end
end)
