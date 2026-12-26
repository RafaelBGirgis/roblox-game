--!nonstrict
-- Travelling to found places: the real TravelService with its real rules, on stand-ins for bodies, time and the
-- network. Every refusal, the wait before the jump, and where golems of all sizes end up.
local Vector = {}
local function vector(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, Vector)
end
Vector.__index = Vector
Vector.__add = function(a, b)
	return vector(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
Vector.__mul = function(a, b)
	return vector(a.X * b, a.Y * b, a.Z * b)
end

return function(h)
	local check, expect = h.check, h.expect
	local sources = require("./sources")

	-- One server --------------------------------------------------------------------------------------------------------
	local function start()
		local server = { Now = 100, Sent = {}, Jumps = {}, Threads = {}, Solid = false, Deep = {}, Fighting = {} }
		local handlers, leaving = {}, nil
		local players, hosts, states = {}, {}, {}
		local services = {}
		local fakes = {
			Remotes = {
				OnServerEvent = function(name, fn)
					handlers[name] = fn
				end,
				FireClient = function(name, player, ...)
					table.insert(server.Sent, { Name = name, Player = player, ... })
				end,
			},
			Body = {
				Scale = function(host)
					return host.Scale
				end,
			},
		}
		local paths, cache = {}, {}
		local function node(path)
			local self = setmetatable({}, {
				__index = function(_, key)
					if key == "WaitForChild" then
						return function(target, name)
							return target[name]
						end
					elseif key == "Parent" then
						return node((string.gsub(path, "/?[^/]*$", "")))
					end
					return node(if path == "" then key else `{path}/{key}`)
				end,
			})
			paths[self] = path
			return self
		end
		local root = node("")
		local game = {}
		function game:GetService(name)
			if name == "ReplicatedStorage" then
				return {
					Shared = root,
					WaitForChild = function()
						return root
					end,
				}
			elseif name == "Players" then
				server.Players.GetPlayers = function()
					return table.clone(players)
				end
				return server.Players
			end
			return {
				GetTagged = function()
					return {}
				end,
			}
		end
		server.Players = {
			PlayerRemoving = {
				Connect = function(_, fn)
					leaving = fn
				end,
			},
		}
		local env
		local function load(path)
			if fakes[path] then
				return fakes[path]
			elseif cache[path] == nil then
				local chunk = assert(loadstring(sources[path], `={path}`))
				setfenv(chunk, setmetatable({ script = node(path) }, { __index = env }))
				cache[path] = { chunk() }
			end
			return cache[path][1]
		end
		local function space(x, y, z)
			return { Position = vector(x, y, z), X = x, Y = y, Z = z }
		end
		env = setmetatable({
			game = game,
			require = function(target)
				return load(paths[target])
			end,
			Vector3 = { new = vector },
			Color3 = h.Color3,
			CFrame = {
				new = function(at)
					return space(at.X, at.Y, at.Z)
				end,
				lookAt = function(at, to)
					local frame = space(at.X, at.Y, at.Z)
					frame.To = to
					return frame
				end,
			},
			Enum = setmetatable({}, {
				__index = function()
					return setmetatable({}, {
						__index = function(_, name)
							return name
						end,
					})
				end,
			}),
			OverlapParams = {
				new = function()
					return {}
				end,
			},
			workspace = {
				FindFirstChild = function() end, -- no scenery: tests/arrival_run.luau looks at that
				GetPartBoundsInBox = function()
					local part = {
						IsA = function()
							return false
						end,
					}
					return if server.Solid then { part } else {}
				end,
			},
			os = {
				clock = function()
					return server.Now
				end,
			},
			task = {
				wait = function(seconds)
					coroutine.yield(seconds)
				end,
			},
			warn = function(text)
				error(text, 0)
			end,
		}, { __index = getfenv() })

		services.BodyService = {
			GetHost = function(_, player)
				return hosts[player], 0
			end,
			BodyPosition = function(_, host)
				return host.At
			end,
			Teleport = function(_, player, frame)
				table.insert(server.Jumps, { Player = player, Frame = frame })
				hosts[player].At = frame.Position
			end,
		}
		services.TownService = {
			GetState = function(_, id)
				return states[id]
			end,
		}
		services.DeepService = {
			IsDeep = function(_, player)
				return server.Deep[player] == true
			end,
		}
		services.BattleService = {
			IsFighting = function(_, id)
				return server.Fighting[id] == true
			end,
		}
		services.NpcService = {
			GetHost = function()
				return { Scale = 8, At = vector(70, 0, -70) }
			end,
		}
		server.Travel = load("Server/TravelService")
		server.Travel:Init(services)
		server.Travel:Start()
		server.Hosts, server.States = hosts, states

		function server.Join(id, scale)
			local player = { UserId = id, Name = `Player{id}`, Parent = server.Players, Streamed = nil }
			function player:RequestStreamAroundAsync(at)
				player.Streamed = at
			end
			local humanoid = { Health = 100 }
			hosts[player] = {
				Scale = scale or 4,
				At = vector(0, 0, 0),
				Humanoid = humanoid,
				Sitting = false,
				FindFirstChildOfClass = function()
					return humanoid
				end,
				GetAttribute = function(self, name)
					return if name == "Sitting" then self.Sitting else nil
				end,
			}
			states[id] = {
				MostPeople = 1000,
				Totals = {},
				Discoveries = { WayElderwood = true, WayHome = true, OldBoot = true },
			}
			table.insert(players, player)
			return player
		end
		function server.Leave(player)
			player.Parent = nil
			table.remove(players, table.find(players, player))
			leaving(player)
		end
		-- As if the player had sent it. The handler stops at its first wait.
		function server.Ask(player, ...)
			local thread = coroutine.create(handlers.Travel)
			local ok, problem = coroutine.resume(thread, player, ...)
			check(ok, tostring(problem))
			table.insert(server.Threads, thread)
		end
		function server.Wait(seconds)
			server.Now += seconds
			for _, thread in table.clone(server.Threads) do
				if coroutine.status(thread) == "suspended" then
					local ok, problem = coroutine.resume(thread)
					check(ok, tostring(problem))
				end
			end
		end
		-- The last word to a player: the text of a message, or the step of a journey
		function server.Told(player)
			for index = #server.Sent, 1, -1 do
				if server.Sent[index].Player == player then
					return server.Sent[index][1], server.Sent[index].Name
				end
			end
			return nil
		end
		return server
	end

	local Discoveries = h.load("Config/DiscoveryConfig")
	local Config = h.load("Config/TravelConfig")
	local World = h.load("Config/WorldConfig")
	local Remotes = h.load("Config/RemoteConfig")
	local function flat(a, b)
		return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
	end

	h.test("a found stone takes the golem there, once the screen is covered", function()
		local server = start()
		local ann = server.Join(1)
		server.Ask(ann, "WayElderwood")
		expect(server.Told(ann)).toBe("Go")
		expect(#server.Jumps).toBe(0)
		server.Wait(Config.FadeSeconds)
		expect(#server.Jumps).toBe(1)
		expect(server.Told(ann)).toBe("There")
		local stone = Discoveries.WayElderwood
		local frame = server.Jumps[1].Frame
		check(flat(frame, stone.Position) > stone.Radius, "stands in the stone")
		check(flat(frame, stone.Position) < stone.Radius + 40, "far from the stone")
		check(ann.Streamed ~= nil, "the land there was not sent ahead")
	end)

	h.test("nonsense from a client is dropped without a word", function()
		local server = start()
		local ann = server.Join(1)
		for _, junk in { 5, true, {}, "", "Nowhere", string.rep("x", 5000), 0 / 0, "RuneRunner", "__index" } do
			server.Ask(ann, junk)
		end
		server.Ask(ann, nil)
		expect(#server.Sent).toBe(0)
		expect(#server.Jumps).toBe(0)
		check(Remotes.Travel.MaxCalls and Remotes.Travel.WindowSeconds, "no rate limit")
	end)

	h.test("every refusal says why", function()
		local server = start()
		local ann = server.Join(1)
		local function refused(text, id)
			server.Ask(ann, id or "WayElderwood")
			server.Wait(1)
			local told, name = server.Told(ann)
			expect(name).toBe("Notify")
			check(string.find(told, text) ~= nil, `said "{told}"`)
			expect(#server.Jumps).toBe(0)
		end
		refused("Walk there once", "WayFen")
		refused("Walk there once", "TeaTable")
		refused("Walk there once", "Harrowmead")
		server.Fighting[1] = true
		refused("fight")
		server.Fighting[1] = nil
		server.Deep[ann] = true
		refused("Deep")
		server.Deep[ann] = nil
		server.Hosts[ann].Sitting = true
		refused("Stand up")
		server.Hosts[ann].Sitting = false
		server.Hosts[ann].Humanoid.Health = 0
		refused("not ready")
		server.Hosts[ann].Humanoid.Health = 100
		local state = server.States[1]
		server.States[1] = nil
		refused("not ready")
		server.States[1] = state
		state.MostPeople = 20 -- a region that has not opened: UNLOCKS.md
		refused("Elderwood opens when 135 people")
		state.MostPeople = 1000
		server.Solid = true
		refused("crowded")
		server.Solid = false
		local host = server.Hosts[ann]
		server.Hosts[ann] = nil
		refused("not ready")
		server.Hosts[ann] = host
		server.Ask(ann, "WayElderwood")
		server.Wait(1)
		expect(#server.Jumps).toBe(1) -- a refusal costs no waiting time
	end)

	h.test("one journey at a time, and a rest after it", function()
		local server = start()
		local ann = server.Join(1)
		server.Ask(ann, "WayElderwood")
		server.Ask(ann, "WayHome")
		check(string.find(server.Told(ann), "already"), server.Told(ann))
		server.Wait(1)
		expect(#server.Jumps).toBe(1)
		server.Ask(ann, "WayHome")
		check(string.find(server.Told(ann), `{Config.Cooldown} s`), server.Told(ann))
		server.Wait(Config.Cooldown + 0.1)
		server.Ask(ann, "WayHome")
		server.Wait(1)
		expect(#server.Jumps).toBe(2)
	end)

	h.test("a fight, the Deep or goodbye in the last moment stops the jump", function()
		local server = start()
		local ann, bob = server.Join(1), server.Join(2)
		server.Ask(ann, "WayElderwood")
		server.Fighting[1] = true
		server.Wait(1)
		expect(#server.Jumps).toBe(0)
		expect(server.Told(ann)).toBe("Stay")
		server.Fighting[1] = nil
		server.Ask(ann, "WayElderwood")
		server.Deep[ann] = true
		server.Wait(1)
		expect(#server.Jumps).toBe(0)
		server.Ask(bob, "WayElderwood")
		server.Leave(bob)
		server.Wait(1)
		expect(#server.Jumps).toBe(0)
	end)

	h.test("every hidden place, kingdom and the stair to the Deep can be travelled to", function()
		local Destinations = h.load("Destinations")
		local Realms = h.load("Config/RealmConfig").Realms
		for id, place in Discoveries do
			check((Destinations.Places[id] ~= nil) == not place.Deed, id)
		end
		for id, realm in Realms do
			check(Destinations.Places[id] ~= nil, id)
			local gate = vector(realm.Gate[1], realm.Y + 12, realm.Gate[2])
			expect(Destinations.SiteAt(gate)).toBe(id)
		end
		expect(Destinations.SiteAt(Destinations.Places.DeepDoor.Position)).toBe("DeepDoor")
		expect(Destinations.SiteAt(World.SpawnPosition)).toBeNil()
		expect(Destinations.SiteAt(vector(0, 5000, 0))).toBeNil()
	end)

	h.test("eight golems of any size fit around every place, dry, apart and in its own region", function()
		local Land = h.load("World/Land")
		for id, stone in h.load("Destinations").Places do
			for _, scale in { 4, 7.5, 14 } do
				local server = start()
				local players = {}
				for index = 1, 8 do
					players[index] = server.Join(index, scale)
					server.States[index].Discoveries[id] = true
				end
				for _, player in players do
					server.Ask(player, id) -- all in the same moment
				end
				server.Wait(1)
				expect(#server.Jumps, `{id} at {scale}`).toBe(8)
				for index, jump in server.Jumps do
					local at = jump.Frame
					-- As the camera behind the golem sees it: beside the body, to the right, and in front
					local long = flat(at.To, at)
					local fx, fz = (at.To.X - at.X) / long, (at.To.Z - at.Z) / long
					local behind = h.load("Config/UiConfig").WalkDistance * scale
					local px, pz = stone.Position.X - at.X + fx * behind, stone.Position.Z - at.Z + fz * behind
					local aside = math.deg(math.atan2(pz * fx - px * fz, px * fx + pz * fz))
					-- On a summit he stands nearer (CloseGaps), and the place may be a little less far to the side
					local close = flat(at, stone.Position) < stone.Radius + Config.Gap * scale - 1
					local least = if close then 20 else Config.Aside - 1
					check(
						aside > least and aside < Config.Aside + 1,
						`{id}: {aside} degrees beside the golem at {scale}`
					)
					check(Land.RegionAt(at.X, at.Z) == stone.Region, `{id}: in another region at {scale}`)
					check(at.Y > World.WaterLevel, `{id}: in the water at {scale}`)
					check(flat(at, stone.Position) >= stone.Radius + scale * 0.9, `{id}: too close at {scale}`)
					for other = index + 1, 8 do
						check(flat(at, server.Jumps[other].Frame) > scale * 2, `{id}: in each other at {scale}`)
					end
				end
			end
		end
	end)
end
