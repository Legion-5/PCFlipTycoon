--!strict
-- Who the buyers are and what they say. {price}, {item} and {counter} are
-- filled in. Scammers must always mention shipping first: that's the tell.

return table.freeze({
	Names = table.freeze({
		"Nora", "Dex", "Priya", "Marlon", "Yuki", "Tomasz", "Bea", "Omar", "Lena", "Curtis", "Ines", "Raj",
		"Freya", "Gus", "Mina", "Tariq", "Holly", "Bram", "Sofia", "Kofi", "Elsa", "Jun", "Petra", "Wes",
	}),

	Open = table.freeze({
		Lowballer = {
			"Hey. Best I can do for the {item} is {price}.",
			"{price} cash for the {item}? It's old stuff, be real.",
			"My cousin got one for less. {price}.",
		},
		Fair = {
			"Hi! Is the {item} still available? I can offer {price}.",
			"Looks good. Would you take {price} for the {item}?",
			"I've been looking for one of these. {price}?",
		},
		Impatient = {
			"I need the {item} now. {price}, quick answer please.",
			"In a hurry! {price} for the {item}. Answer fast and I'll add a bit.",
		},
		Collector = {
			"Oh wow, the {item}! I collect these. {price}?",
			"That {item} is exactly what I'm after. I'll pay {price}.",
		},
		Scammer = {
			"Hello dear, I want the {item} for {price}. Ship it first, I pay when it arrives.",
			"I am very interested! {price}. My driver takes the {item} today and I send the money after.",
			"{price}, no problem. Ship first please, payment tomorrow, 100% honest.",
		},
	} :: { [string]: { string } }),

	AskMet = "I'll take the {item} at your price. {price}, deal?",

	Accepted = table.freeze({ "Deal! I'm on my way.", "{counter} works. Coming over now.", "Fine, {counter}. See you in a minute." }),
	CounterBack = table.freeze({ "Hmm, too much. How about {price}?", "Meet me in the middle: {price}.", "I can stretch to {price}." }),
	Final = table.freeze({ "{price} is my last offer.", "Can't go higher than {price}." }),
	WalkedAway = table.freeze({ "Forget it, I'll look elsewhere.", "You're wasting my time. Bye.", "No thanks, good luck selling it." }),
	ScamCounter = table.freeze({ "Yes yes, {counter} is fine! Ship first, I pay after.", "{counter}, agreed! Send it first and the money comes tomorrow." }),
	Declined = table.freeze({ "OK, no problem.", "Your loss!", "Alright, thanks anyway." }),
	Agreed = table.freeze({ "Great, I'll come and pick it up.", "Perfect. On my way!" }),

	HappyReview = table.freeze({ "Works perfectly. Great seller!", "Exactly as described.", "Smooth deal, thanks!" }),
	AngryReview = table.freeze({ "It's broken! You didn't say anything about that.", "Doesn't work. Test your stuff before you sell it." }),
})
