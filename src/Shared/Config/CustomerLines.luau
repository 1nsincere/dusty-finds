-- CustomerLines.luau (ReplicatedStorage.Shared.Config.CustomerLines)
-- Purpose: what customers say in their speech bubbles (CustomerNpcService sets the model attribute "Say"). Plain data: add lines freely.
-- Owner: Dev 1 (Ace). Kept OUT of Config/Customers on purpose: services loop over every entry of that table as a customer type.

return {
	-- visible habits (docs/23 step 2)
	excited = { "Wow, laruan!", "Mommy, ang cute nito!", "Yehey!" },
	rest = { "Upo muna ako, apo.", "Hay, ang sakit ng tuhod ko.", "Pahinga lang saglit." },
	phone = { "Wait, picture ko lang. 📱", "Send ko sa GC. 📱", "Magkano kaya 'to online? 📱" },
	admire = { "What a fine exhibit.", "Museum quality, ha.", "Ngayon lang ako nakakita nito." },
	mess = { "Ang dumi naman!", "Walisin niyo po yan...", "Ay, ang alikabok!" },
	wow = { "Grabe, ang ganda!", "Legit?! Ang rare niyan!", "Shocks, jackpot shop!" },
	-- said while looking at a shelf they pass (not the item they end up buying)
	inspect = { "Uy, cute nito.", "Hmm, pwede.", "Magkano kaya 'to?", "Ang linis ng pagka-restore ah.", "Meron nito si Lola dati!", "Wait, ang aesthetic.", "Pang-display sa sala 'to." },
	-- two shoppers side by side: one remarks, the other replies; cheer = someone nearby bought something big
	remark = { "Uy, nakita mo 'to?", "Ang ganda ng shop na 'to 'no?", "Bibili ka ba niyan?", "Parang gusto ko 'to, ikaw?" },
	reply = { "Oo nga, ang ganda!", "Go na, sayang!", "Mahal siguro pero worth it.", "Same, kanina ko pa tinitignan." },
	cheer = { "Sana all!", "Ang yaman naman!", "Congrats po!", "Grabe, binili talaga!" },
	look = { "Hmm…", "Ooh, what's this?", "Let me see…", "Interesting…" },
	buy = { "I'll take it!", "Cute! Sold.", "That's the one!", "Perfect!" },
	think = { "Hmm… let me think about it.", "I'll look around a bit more.", "Not sure yet…" },
	back = { "I changed my mind!", "I keep thinking about this one.", "Okay, I'm back!" },
	hello = { "Hello? Anyone at the till?", "Excuse me!", "Um… I'd like to pay?" },
	gone = { "Never mind, I'll come back another day.", "Too slow for me, bye!" },
	-- Pasko (Dec 1 - Jan 6): now and then a customer greets with these instead of the plain look / buy / deal lines (CustomerNpcService.say)
	pasko = { "Maligayang Pasko!", "Merry Christmas! 🎄", "Ooh, so festive in here!", "Love the parols!", "Para sa Noche Buena!", "A gift for Ate! Sold!", "Happy holidays, po!" },
	-- haggling: %d = the discount asked, in percent
	haggle = { "Psst… can I get %d%% off?", "Would you do %d%% off for me?", "%d%% off and it's a deal?", "Come on, %d%% off, please?" },
	deal = { "Deal! Thank you!", "Yes! You're the best.", "Pleasure doing business!" },
	grumble = { "Fine… full price then.", "Hmph. Okay, okay.", "You drive a hard bargain." },
	refused = { "Then forget it!", "Too expensive, bye!", "No deal, then. Goodbye." },
	-- critiques, by what put them off
	critique = {
		scratched = { "It's a bit scratched.", "Hmm, it's seen better days.", "Needs more polish, honestly." },
		notWanted = { "Not really what I'm after.", "Pretty, but not what I wanted.", "I was looking for something else." },
		plainShop = { "This shop looks a little… plain.", "I expected more from this place.", "Not many nice things here." },
		pricey = { "A bit pricey for me.", "Hmm, too much.", "I can find it cheaper." },
	},
}
