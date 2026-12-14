--!strict
-- Diegetic 1979 Cassette Log transcripts & subtitle timings for Relay Station 9-B.

export type CassetteLine = {
	Text: string,
	Duration: number,
}

export type CassetteLog = {
	Id: string,
	Title: string,
	Speaker: string,
	Sector: number,
	Lines: { CassetteLine },
}

local CassetteLogs = {}

CassetteLogs.Logs = {
	Cassette_1 = {
		Id = "Cassette_1",
		Title = "LOG #1 — ROUTINE OVERLOAD",
		Speaker = "CHIEF ENGINEER VANCE (1979)",
		Sector = 1,
		Lines = {
			{ Text = "Vance here. The boys in Intake say the water's humming again.", Duration = 3.6 },
			{ Text = "Not the turbines — the copper itself.", Duration = 3.0 },
			{ Text = "Tell Switchboard not to throw Breaker B until someone's got a ground clamp on the relay...", Duration = 4.4 },
			{ Text = "...or the whole wall lights up.", Duration = 3.0 },
		},
	},
	Cassette_2 = {
		Id = "Cassette_2",
		Title = "LOG #2 — VOICE ON CHANNEL 4",
		Speaker = "CHIEF ENGINEER VANCE (1979)",
		Sector = 2,
		Lines = {
			{ Text = "I heard Miller calling from Corridor C — same voice, same cough...", Duration = 3.8 },
			{ Text = "...only Miller's been sitting in the rail-car with me for twenty minutes.", Duration = 3.8 },
			{ Text = "Watch the waveform on Cam 2. If the wave's flat-topped, seal the bulkhead.", Duration = 4.2 },
		},
	},
	Cassette_3 = {
		Id = "Cassette_3",
		Title = "LOG #3 — CUT THE SHAFT",
		Speaker = "CHIEF ENGINEER VANCE (1979)",
		Sector = 3,
		Lines = {
			{ Text = "It isn't broadcasting out. It's listening in.", Duration = 3.4 },
			{ Text = "Purge the banks, pull the main breaker, and run for the cage...", Duration = 3.8 },
			{ Text = "...don't look back when the static clears.", Duration = 3.2 },
		},
	},
} :: { [string]: CassetteLog }

function CassetteLogs.Get(id: string): CassetteLog?
	return CassetteLogs.Logs[id]
end

return CassetteLogs
