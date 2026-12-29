--!strict
-- What a deed is: something to do at a place in the overworld, with the body, that brings the kingdom goods. The other modules of
-- this folder are lists of deeds, one for each region. The rules are in Shared/DeedRules, the server's part in DeedService.
export type Kind =
	"Reach" -- be within Radius of At
	| "Stand" -- be there and stand still for Seconds
	| "Sit" -- be there and sit for Seconds
	| "Stomp" -- land from a jump there, Count times
	| "Run" -- keep running inside Radius for Seconds
	| "Rain" -- stand in the rain for Seconds, anywhere

export type Step = {
	Kind: Kind,
	Text: string, -- what to do now, at most 40 letters
	X: number, -- where; the ground there is asked of Shared/World/Land
	Z: number,
	Radius: number, -- 25 or more: the largest golem is 28 wide
	Seconds: number?, -- Stand, Sit, Run and Rain
	Count: number?, -- Stomp
	Carry: string?, -- what the golem carries on the way here, a key of Carries in client/Deeds/<Region>
	Within: number?, -- seconds from the last step until this one must be done
	NightOnly: boolean?,
}

export type Deed = {
	Id: string, -- starts with the region's id, only letters
	Name: string,
	Hint: string, -- one line, seen before it begins
	Done: string, -- one line from the tiny people when it is done
	Steps: { Step }, -- it begins by coming to the first one
	Reward: { [string]: number }, -- keys of GoodsConfig, or Coins
	Again: number, -- seconds until it can be done again; 600 or more
	Rune: string?, -- only in Giants' Rest: a key of RuneConfig, given the first time
	Order: number,
}

return {}
