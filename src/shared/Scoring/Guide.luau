--!strict
-- How to play, in chapters: the pages of the book in the menu. docs/HOW_TO_PLAY.md is written from this by tools/guide.luau.
-- key and pad: what to press, where there is something to press. On a phone the buttons carry their own names.
export type Line = { name: string, text: string, key: string?, pad: string?, touch: string? }
export type Chapter = { name: string, title: string, lines: { Line } }

local chapters: { Chapter } = {
	{
		name = "Driving", title = "At the wheel", lines = {
			{ name = "Gas and brake", text = "Standing still, the brake backs you up.", key = "W S", pad = "R2 L2", touch = "Gas, Brake" },
			{ name = "Steer", text = "Small moves. The faster you go, the less it takes.", key = "A D", pad = "Left stick", touch = "Left, Right" },
			{ name = "Handbrake", text = "Tap it going into a bend and the back comes round. Then steer the way you slide.", key = "Space", pad = "A", touch = "Drift" },
			{ name = "Nitrous", text = "Needs a bottle from Customize. It fills up again by itself.", key = "Shift", pad = "B", touch = "Nitro" },
			{ name = "Look", text = "Behind the car, over the hood, or from the seat.", key = "C", pad = "Y", touch = "View" },
			{ name = "Horn, radio", text = "Most slow drivers move over when you honk. The radio has four stations, or none.", key = "F, Z", pad = "L3", touch = "Horn, Radio" },
		},
	},
	{
		name = "Your car", title = "Looking after it", lines = {
			{ name = "Gears", text = "Choose Manual in Settings, Driving. Going too fast for a lower gear, the box says no.", key = "I K", pad = "R1 L1", touch = "Gear +, Gear -" },
			{ name = "Tires", text = "Sliding and spinning wheels wear them down, and worn ones hold less. Hot ones go faster." },
			{ name = "Engine", text = "Hard knocks where it sits cost power, and so does staying on the limiter. In the end it coughs." },
			{ name = "A new run", text = "Starts with new tires and a healthy engine. So does a second chance." },
			{ name = "Your own keys", text = "Settings, Keys. The ones in this book are how they come." },
		},
	},
	{
		name = "Points", title = "What pays", lines = {
			{ name = "Distance and speed", text = "Every metre counts, and from 80 km/h on it counts for more. More traffic, night and rain pay extra." },
			{ name = "Close passes", text = "Squeeze past another car. Right between two of them is a lane split, and more in a row pay more." },
			{ name = "The wrong side", text = "Points for every metre among oncoming traffic, from 40 km/h." },
			{ name = "Drifts", text = "The further sideways and the longer, the more." },
			{ name = "Wrecking things", text = "Bins, signs, stalls, lamps and small trees. The more in one go, the better. They never end a run." },
			{ name = "The combo", text = "Tricks in a row multiply everything, up to eight times. It fades after 6 seconds without one, and a knock ends it." },
		},
	},
	{
		name = "Slipstream", title = "Tuck in", lines = {
			{ name = "1. Get behind somebody", text = "Follow closely, right in their lane, and quicker than 75 km/h. The bar starts to fill." },
			{ name = "2. Hold it", text = "Stay there until the bar reaches the bright part and says PULL OUT." },
			{ name = "3. Pull out", text = "Stay on the gas and steer into the free lane. The slingshot pushes you past." },
			{ name = "Look first", text = "You will be quick. Pick the gap before you leave the slipstream." },
			{ name = "Big ones are better", text = "Behind a truck the slipstream reaches half as far again." },
		},
	},
	{
		name = "Runs", title = "One run", lines = {
			{ name = "How it ends", text = "One big crash and it is over. Small knocks dent the car and slow it down." },
			{ name = "Cash", text = "Ten points are a dollar. You get it after a wreck as well." },
			{ name = "A new one", text = "Cashes in what you have and starts with a fresh car.", key = "R", pad = "Select", touch = "New run" },
			{ name = "Garage", text = "Cashes in and takes you home.", key = "M", pad = "After a run: B", touch = "Garage" },
			{ name = "Other racers", text = "They weave through the traffic too. Catch one, honk, and race to the gate. A win pays cash on the job card.", key = "F", pad = "L3", touch = "Tap the card" },
			{ name = "Daily jobs", text = "Three small ones every day, under Missions. Badges are under Records. Both pay cash." },
		},
	},
	{
		name = "Kinds", title = "Kinds of runs", lines = {
			{ name = "Night Shift", text = "Odd jobs from the phone. Hearts show what the passenger thinks of your driving. Stars bring new callers." },
			{ name = "Endless and Highway", text = "Until you wreck. Now and then a money truck to ram or a runaway to catch. On Highway, go between the lanes." },
			{ name = "Time attack", text = "A gate every 800 m gives time, less each time. Close passes add a second or two. A wreck costs 2.5 seconds." },
			{ name = "Police chase", text = "Keep out of sight for 11 seconds to lose them. Standing still beside one ends it. From the third star there are road blocks." },
			{ name = "Drift", text = "Two laps. Angle and speed make points, and a longer chain multiplies them. Touch the corners. A wall costs the multiplier." },
			{ name = "Gymkhana", text = "One task after the other against the clock. Follow the arrow. Every cone adds two seconds." },
		},
	},
	{
		name = "Garage", title = "Spending it", lines = {
			{ name = "First buy", text = "An exhaust or an intake. A little more power for little money." },
			{ name = "Parts", text = "Wheels, wings, engine, gearing, nitrous. Some change how she drives, some only how she looks." },
			{ name = "Paint and wraps", text = "Any colour can be mixed. Full-colour liveries are on the Wraps page." },
			{ name = "Tuning", text = "Garage, Tuning. Brakes, bias, height, springs and gearing, for free, and each car keeps its own." },
			{ name = "Cars", text = "Sixteen of them. The kei car is the cheapest, the supercar the dream. Each keeps its own parts." },
			{ name = "What to save for", text = "The card under your cash in the main menu says what is next and how much is missing." },
		},
	},
	{
		name = "Trailers", title = "Towing", lines = {
			{ name = "Hook one up", text = "In Customize, on the page with the tow bar. Not every car can pull." },
			{ name = "Deliveries", text = "After a few seconds on the road somebody offers a job. Take it before it is gone.", key = "J", pad = "R3", touch = "The card" },
			{ name = "Careful", text = "Hard bends, kerbs and knocks break some of the load. What is left decides the pay." },
			{ name = "Braking", text = "It pushes. Leave twice the room." },
			{ name = "Backing up", text = "Steer the wrong way round, and slowly." },
		},
	},
	{
		name = "Friends", title = "Together", lines = {
			{ name = "Host a room", text = "Play, Multiplayer, Host a room. Give the five letters to your friends." },
			{ name = "The host decides", text = "Mode, traffic, contact, weather, and when everybody sets off." },
			{ name = "Race", text = "First over the distance wins. A wreck costs two and a half seconds." },
			{ name = "Last one driving", text = "One car each. After a minute whoever is furthest behind is out, then another every 30 seconds." },
			{ name = "Team score", text = "Everybody's points fill one goal, which pays everyone." },
			{ name = "Ride along", text = "Sit in a friend's car and get half of what their runs pay." },
		},
	},
	{
		name = "Extras", title = "Good to know", lines = {
			{ name = "Photo mode", text = "Everything stands still and the camera is yours. Only when you drive alone.", key = "O", pad = "X", touch = "Photo" },
			{ name = "Time of day", text = "Let it pass, or pick one.", key = "N" },
			{ name = "Doors, hood, boot", text = "They all open. Shut them before you set off.", key = "1 to 4", pad = "D-pad down", touch = "Doors, Hood, Boot" },
			{ name = "Lights", text = "They come on by themselves when it gets dark.", key = "L", pad = "D-pad up", touch = "Lights" },
			{ name = "It stutters?", text = "Settings, Picture, Fast. Automatic sorts itself out." },
			{ name = "Too hard?", text = "Turn the assists up in Settings, and the traffic down." },
		},
	},
}
return chapters
