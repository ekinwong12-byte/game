class_name Goals
## The goal ladder: one goal is active at a time, and each pays a cash reward when completed.
## `kind` names the stat main.gd measures (see main.goal_progress()).

const LIST := [
	{"kind": "served", "target": 10, "reward": 50, "text": "Serve 10 guests"},
	{"kind": "tables", "target": 3, "reward": 60, "text": "Own 3 tables"},
	{"kind": "decor", "target": 1, "reward": 60, "text": "Place a decoration (Build)"},
	{"kind": "day_earn", "target": 300, "reward": 80, "text": "Earn $300 in one day"},
	{"kind": "served", "target": 50, "reward": 100, "text": "Serve 50 guests"},
	{"kind": "vips", "target": 1, "reward": 150, "text": "Serve a VIP party"},
	{"kind": "dishes", "target": 2, "reward": 150, "text": "Have 2 dishes on the menu"},
	{"kind": "chefs", "target": 2, "reward": 150, "text": "Hire a second chef"},
	{"kind": "decor", "target": 5, "reward": 180, "text": "Place 5 decorations"},
	{"kind": "level", "target": 4, "reward": 200, "text": "Reach restaurant level 4"},
	{"kind": "rating", "target": 4.5, "reward": 200, "text": "Reach a 4.5 star rating"},
	{"kind": "served", "target": 150, "reward": 250, "text": "Serve 150 guests"},
	{"kind": "tables", "target": 5, "reward": 250, "text": "Own 5 tables"},
	{"kind": "day_earn", "target": 1000, "reward": 300, "text": "Earn $1,000 in one day"},
	{"kind": "dishes", "target": 4, "reward": 300, "text": "Have 4 dishes on the menu"},
	{"kind": "style", "target": 6, "reward": 350, "text": "Reach 6 points in one style"},
	{"kind": "expansion", "target": 1, "reward": 400, "text": "Open the West Wing"},
	{"kind": "vips", "target": 10, "reward": 400, "text": "Serve 10 VIP parties"},
	{"kind": "rating", "target": 4.8, "reward": 500, "text": "Reach a 4.8 star rating"},
	{"kind": "served", "target": 500, "reward": 600, "text": "Serve 500 guests"},
	{"kind": "decor", "target": 20, "reward": 800, "text": "Place 20 decorations"},
	{"kind": "style", "target": 12, "reward": 800, "text": "Reach 12 points in one style"},
	{"kind": "dishes", "target": 8, "reward": 700, "text": "Have 8 dishes on the menu"},
	{"kind": "staff_level", "target": 5, "reward": 600, "text": "Train a staff member to level 5"},
	{"kind": "guestbook", "target": 40, "reward": 800, "text": "Meet 40 different guests"},
	{"kind": "day_earn", "target": 2500, "reward": 1000, "text": "Earn $2,500 in one day"},
	{"kind": "expansion", "target": 2, "reward": 1200, "text": "Open the Grand Hall"},
	{"kind": "level", "target": 12, "reward": 1500, "text": "Reach restaurant level 12"},
	{"kind": "expansion", "target": 3, "reward": 2000, "text": "Open the Garden Terrace"},
]


## After the ladder: endless master goals, taking turns between a big day, total guests and
## VIP parties, each a step harder than the last.
static func goal(i: int) -> Dictionary:
	if i < LIST.size():
		return LIST[i]
	var k := i - LIST.size()
	var step := k / 3
	match k % 3:
		0:
			var t := 4000 + 2000 * step
			return {"kind": "day_earn", "target": t, "reward": 1500 + 500 * step, "text": "Master goal: earn $%d in one day", "arg": t}
		1:
			var t := 1000 * (step + 1)
			return {"kind": "served", "target": t, "reward": 1200 + 400 * step, "text": "Master goal: serve %d guests in total", "arg": t}
	var t := 20 + 15 * step
	return {"kind": "vips", "target": t, "reward": 1500 + 500 * step, "text": "Master goal: serve %d VIP parties", "arg": t}


static func is_master(i: int) -> bool:
	return i >= LIST.size()


static func text(g: Dictionary) -> String:
	return TranslationServer.translate(g.text) % g.arg if g.has("arg") else TranslationServer.translate(g.text)
