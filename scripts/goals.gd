class_name Goals
## The goal ladder: one goal is active at a time, and each pays a cash reward when completed.
## `kind` names the stat main.gd measures (see main.goal_progress()).

const LIST := [
	{"kind": "served", "target": 10, "reward": 50, "text": "Serve 10 guests"},
	{"kind": "tables", "target": 3, "reward": 60, "text": "Own 3 tables"},
	{"kind": "decor", "target": 1, "reward": 60, "text": "Buy a decoration"},
	{"kind": "day_earn", "target": 300, "reward": 80, "text": "Earn $300 in one day"},
	{"kind": "served", "target": 50, "reward": 100, "text": "Serve 50 guests"},
	{"kind": "vips", "target": 1, "reward": 150, "text": "Serve a VIP party"},
	{"kind": "dishes", "target": 2, "reward": 150, "text": "Have 2 dishes on the menu"},
	{"kind": "chefs", "target": 2, "reward": 150, "text": "Hire a second chef"},
	{"kind": "decor", "target": 4, "reward": 180, "text": "Own 4 decorations"},
	{"kind": "rating", "target": 4.5, "reward": 200, "text": "Reach a 4.5 star rating"},
	{"kind": "served", "target": 150, "reward": 250, "text": "Serve 150 guests"},
	{"kind": "tables", "target": 5, "reward": 250, "text": "Own 5 tables"},
	{"kind": "day_earn", "target": 1000, "reward": 300, "text": "Earn $1,000 in one day"},
	{"kind": "dishes", "target": 4, "reward": 300, "text": "Have 4 dishes on the menu"},
	{"kind": "decor", "target": 7, "reward": 350, "text": "Own 7 decorations"},
	{"kind": "vips", "target": 10, "reward": 400, "text": "Serve 10 VIP parties"},
	{"kind": "rating", "target": 4.8, "reward": 500, "text": "Reach a 4.8 star rating"},
	{"kind": "served", "target": 500, "reward": 600, "text": "Serve 500 guests"},
	{"kind": "decor", "target": 10, "reward": 800, "text": "Buy every decoration"},
	{"kind": "dishes", "target": 6, "reward": 700, "text": "Put all 6 dishes on the menu"},
	{"kind": "staff_level", "target": 5, "reward": 600, "text": "Train a staff member to level 5"},
	{"kind": "guestbook", "target": 40, "reward": 800, "text": "Meet 40 different guests"},
	{"kind": "day_earn", "target": 2500, "reward": 1000, "text": "Earn $2,500 in one day"},
	{"kind": "branch", "target": 2, "reward": 1500, "text": "Open a second branch"},
]
