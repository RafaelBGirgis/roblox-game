--!strict
-- What is special about the battle for Harrowmead on a player's screen (WAR.md): what to do now.
return {
	Update = function(kit: any)
		local info: any = kit.Info
		if info.Ours == nil then
			return
		end
		kit.Clock(info.Left)
		local gate: any, lord: any, mine: any = nil, nil, nil
		for _, body in kit.War.Bodies do
			if body.Kind == "Gate" then
				gate = body
			elseif body.Side == kit.Me then
				mine = body
			elseif body.Kind == "Golem" and body.Side < 0 then
				lord = body
			end
		end
		local count = `{info.Ours} against {info.His}`
		if info.Over then
			kit.Goal(
				if lord and lord.Down then "The warlord has fallen. Harrowmead is yours!" else "The battle is over."
			)
		elseif mine and mine.Down then
			kit.Goal(`Your golem has fallen. Win with the soldiers you have! {count}.`)
		elseif gate and not gate.Down then
			kit.Goal(`Break the gate: send your squads, throw rocks. {count}.`, 1 - gate.Health / gate.Most)
		elseif lord and not lord.Down then
			kit.Goal(`The gate is open! Bring the warlord down. {count}.`, 1 - lord.Health / lord.Most)
		else
			kit.Goal(`The warlord has fallen! Beat the last of his men. {count}.`)
		end
	end,
	Events = function(kit: any, events: { any })
		for _, event in events do
			if event.Kind == "BodyDown" then
				local body = kit.War.Bodies[event.Body]
				if body and body.Kind == "Gate" then
					kit.Say("The gate is broken!", "Good")
				elseif body and body.Side < 0 then
					kit.Say("The warlord has fallen! Nobody comes out of him any more.", "Good")
				end
			end
		end
	end,
}
