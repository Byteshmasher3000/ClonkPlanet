extends RefCounted

var homes := OptionButton.new()
var list := VBoxContainer.new()
var hire: Button
var food: Button
var stats := Label.new()
var last := -1
var signature := ""
var rows := []
var overview := Label.new()
var tab := 0
var bar := HBoxContainer.new()

func setup(b,r):
	r.grid.columns = 1
	r.recipe_scroll.custom_minimum_size.x = 464
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 434
	r.grid.add_child(box)
	if b.model == b.HALL:
		var tabs := HBoxContainer.new()
		box.add_child(tabs)
		var group := ButtonGroup.new()
		for i in 3:
			var button = r.button(tabs,["Haushalte","Berufe","Versorgung"][i],switch_tab.bind(i))
			button.toggle_mode = true
			button.button_group = group
			button.button_pressed = i==0
			button.custom_minimum_size.y = 32
	overview.add_theme_font_size_override("font_size",14)
	overview.custom_minimum_size.x = 420
	overview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overview.hide()
	box.add_child(overview)
	box.add_child(bar)
	homes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(homes)
	hire = r.button(bar,"Anwerben · 6",act.bind(b,true))
	food = r.button(bar,"2 Brot · 6",act.bind(b,false))
	stats.add_theme_font_size_override("font_size",13)
	stats.add_theme_color_override("font_color",Color("#ffda8b"))
	box.add_child(stats)
	box.add_child(list)
	homes.item_selected.connect(func(_i): signature = ""; last = -1)
	refresh(b,r)

func switch_tab(i: int):
	tab = i
	overview.visible = tab>0
	bar.visible = tab==0
	stats.visible = tab==0
	list.visible = tab==0
	last = -1

func act(b,recruit):
	if homes.selected < 0:
		return
	var h = homes.get_item_metadata(homes.selected)
	if is_instance_valid(h) and not h.is_queued_for_deletion():
		if recruit:
			h.hire()
		else:
			h.buy_food()
		last = -1

func change(index: int,person):
	person.job = index
	last = -1

func refresh(b,r):
	if Time.get_ticks_msec()<last:
		return
	last = Time.get_ticks_msec()+400
	var s: Dictionary = b.City.census(b)
	r.title.text = b.NAMES[b.model]+" · "+(b.STAGES[s.stage] if s.beds else "Keine Unterkunft")
	r.status.text = "%d/%d Bewohner · %d Berufe · %d Münzen\nBrot %d   ·   Zufriedenheit %d %%   ·   %02d Uhr" % [s.people,s.beds,s.jobs.size(),b.world.market.coins,s.bread,s.mood,b.nature.hour]
	r.town_hint.text = s.hint
	if tab>0:
		var lines := PackedStringArray()
		if tab==1:
			lines.append("Besetzung   ·   Beruf   ·   Arbeitsplatz")
			var jobs := ["Feld + Hof","Mühle","Bäckerei","Fabrik","Brandstelle","Lager","Lager","Lager","Baustelle","Schmiede","Stall","Fischerei","Küche","Wohnhäuser","Labor","Handel","Wachdienst","Häuser und Lager"]
			for i in b.JOBS.size():
				lines.append("%02d    %s   ·   %s" % [s.jobs.get(i,0),b.JOBS[i],jobs[i]])
		else:
			var power = b.world.get_node("PowerManager")
			lines.append("Stromproduktion  %d W   ·   Technikstufe %d" % [power.total_production,b.world.research.level])
			for i in range(b.SCHOOL,b.PARK+1):
				lines.append(("✓  " if s.services.has(i) else "–  ")+b.NAMES[i]+"   ·   "+b.City.INFO[i-b.HALL])
		overview.text = "\n".join(lines)
		return
	var options: Array = [b] if b.model == b.BLOCK else s.homes
	if options.size()!=homes.item_count or (homes.selected>=0 and not is_instance_valid(homes.get_item_metadata(homes.selected))):
		homes.clear()
		for h in options:
			homes.add_item(h.town_name())
			homes.set_item_metadata(homes.item_count-1,h)
		if homes.item_count:
			homes.select(0)
	if options.is_empty():
		hire.disabled = true
		food.disabled = true
		stats.text = "Zuerst ein Wohnhaus oder einen Wohnblock bauen."
		clear_rows()
		return
	var h = options[maxi(0,homes.selected)]
	hire.disabled = h.staff.size()>=h.capacity or b.world.market.coins<6
	food.disabled = h.bread>h.LIMIT-2 or b.world.market.coins<6
	stats.text = "%d/%d Betten · %d Brot · %s" % [h.staff.size(),h.capacity,h.bread,("Zuzug in %d s" % ceili(90-h.arrival)) if h.arrival>0 else "Zuzug braucht Brot und gute Stimmung"]
	var token := str(h.get_instance_id())
	for i in h.staff.size():
		h.City.identify(h,h.staff[i],i)
		token += h.staff[i].full_name
	if token != signature:
		clear_rows()
		signature = token
		for p in h.staff:
			var line := HBoxContainer.new()
			list.add_child(line)
			var label := Label.new()
			label.add_theme_font_size_override("font_size",13)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(label)
			var role := OptionButton.new()
			for job in h.JOBS:
				role.add_item(job)
			role.item_selected.connect(change.bind(p))
			line.add_child(role)
			rows.append([label,role])
			list.add_child(HSeparator.new())
	for i in h.staff.size():
		var p = h.staff[i]
		var sites: Array = h.workplaces[p.job]
		var site = null if sites.is_empty() else sites[i%sites.size()]
		var place := "Kein Arbeitsplatz"
		if is_instance_valid(site):
			place = "Lager" if site.is_in_group("warehouses") else ("Einsatz" if p.job==h.FIREFIGHTER else site.NAMES[site.model])
		elif p.job == h.FIREFIGHTER:
			place = "Bereitschaft"
		var duty: String = "Schlaf" if h.sleeping(p) else ("Krank" if p.health<20 else ("Hunger" if p.food<=0 else place))
		rows[i][0].text = "%s · %s\nGesund %d · Satt %d · Energie %d\nLaune %d · EP %d · Talent %s" % [p.full_name,duty,p.health,p.food,p.rest,p.mood,p.xp,h.JOBS[p.talent]]
		rows[i][0].tooltip_text = "Wohnort %s · Arbeitsplatz %s\nDienst 06–22 Uhr · Nachtruhe 22–06 Uhr" % [h.town_name(),place]
		rows[i][1].tooltip_text = "Berufserfahrung %d EP · Talent gibt 20 %% Bonus" % p.skills.get(p.job,0)
		rows[i][1].select(p.job)

func clear_rows():
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	rows.clear()
	signature = ""
