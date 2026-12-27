extends Node2D

const UPDATE_INTERVAL = 0.2

var update_timer := 0.0

var producers: Dictionary = {}
var consumers: Dictionary = {}

# Ein Speicher ist weder ein normaler Erzeuger noch ein Verbraucher.
# Der Manager haelt Energie und geplante Lade-/Entladeleistung.
var storages: Dictionary = {}
var storage_step := 1.0 / 60.0

var total_production := 0.0
var total_consumption := 0.0
var total_delivered := 0.0
var available_power := 0.0

var total_stored_energy := 0.0
var total_storage_capacity := 0.0
var total_charging_power := 0.0
var total_discharging_power := 0.0

var network_stats: Dictionary = {}


func _physics_process(delta):

	# Nur hier wird gespeicherte Energie mit verstrichener Zeit verrechnet.
	# Sofortige Netz-Updates durch Kabel oder Werkstatt planen nur Leistung.
	storage_step = maxf(delta, 0.000001)

	if not storages.is_empty():
		apply_storage_energy(delta)
		update_power_networks()
		update_timer = 0.0
		return

	update_timer += delta

	if update_timer >= UPDATE_INTERVAL:

		update_timer = 0.0

		update_power_networks()


# Stromerzeuger registrieren
func register_producer(
	producer: Node2D,
	output: float,
	network_id: int = 0
):

	producers[producer] = {
		"output": maxf(0.0, output),
		"network": network_id
	}


# Stromverbraucher registrieren
func register_consumer(
	consumer: Node2D,
	demand: float,
	network_id: int = 0
):

	consumers[consumer] = {
		"demand": maxf(0.0, demand),
		"network": network_id,
		"powered": false
	}


# Erzeugungsleistung veraendern
func set_production(
	producer: Node2D,
	output: float
):

	if producers.has(producer):

		producers[producer]["output"] = (
			maxf(0.0, output)
		)


# Energiespeicher registrieren. Netz -1 = noch nicht verkabelt zugewiesen.
func register_storage(
	storage: Node2D,
	capacity: float,
	initial_energy: float,
	max_charge: float,
	max_discharge: float,
	network_id: int = -1
):

	if storages.has(storage):
		return

	var limit := maxf(0.0, capacity)

	storages[storage] = {
		"capacity": limit,
		"energy": clampf(initial_energy, 0.0, limit),
		"max_charge": maxf(0.0, max_charge),
		"max_discharge": maxf(0.0, max_discharge),
		"charge_power": 0.0,
		"discharge_power": 0.0,
		"network": network_id
	}


# Zustand fuer die Batterieanzeige lesen.
func get_storage_state(storage: Node2D) -> Dictionary:

	if storages.has(storage):
		return storages[storage].duplicate()

	return {}


# Die zuletzt geplante Leistung genau einmal pro Physikschritt anwenden.
func apply_storage_energy(delta: float):

	for storage in storages.keys():

		if not is_instance_valid(storage):
			storages.erase(storage)
			continue

		if storage.is_queued_for_deletion():
			storages.erase(storage)
			continue

		var data: Dictionary = storages[storage]
		var energy_delta: float = (
			data["charge_power"] - data["discharge_power"]
		) * delta

		data["energy"] = clampf(
			data["energy"] + energy_delta,
			0.0,
			data["capacity"]
		)


# Strombedarf veraendern
func set_demand(
	consumer: Node2D,
	demand: float
):

	if consumers.has(consumer):

		consumers[consumer]["demand"] = (
			maxf(0.0, demand)
		)


# Objekt aus dem Stromnetz entfernen
func unregister_object(object: Node2D):

	producers.erase(object)
	consumers.erase(object)
	storages.erase(object)


# Stromnetz zuweisen
func set_network(
	object: Node2D,
	network_id: int
):

	if producers.has(object):

		producers[object]["network"] = network_id

	if consumers.has(object):

		consumers[object]["network"] = network_id

	if storages.has(object):

		storages[object]["network"] = network_id


# Neues Stromnetz vorbereiten
func ensure_network(network_id: int):

	if not network_stats.has(network_id):

		network_stats[network_id] = {
			"production": 0.0,
			"consumption": 0.0,
			"delivered": 0.0,
			"available": 0.0,
			"storage_nodes": [],
			"storage_available": 0.0,
			"charging": 0.0,
			"discharging": 0.0
		}


# Maximal verfuegbare Entladeleistung fuer den naechsten Physikschritt.
func get_storage_discharge_limit(data: Dictionary) -> float:

	return minf(
		data["max_discharge"],
		data["energy"] / storage_step
	)


# Nur so viel aus den Speichern entnehmen, wie ein Verbraucher benoetigt.
func plan_discharge(stats: Dictionary, amount: float):

	var remaining := amount

	for storage in stats["storage_nodes"]:

		if remaining <= 0.0:
			break

		var data: Dictionary = storages[storage]
		var free_power := maxf(
			0.0,
			get_storage_discharge_limit(data) - data["discharge_power"]
		)

		var used := minf(remaining, free_power)

		data["discharge_power"] += used
		stats["discharging"] += used
		stats["storage_available"] = maxf(0.0, stats["storage_available"] - used)
		total_discharging_power += used

		remaining -= used


# Nur ueberschuessige Erzeugerleistung speichern.
func plan_charging(stats: Dictionary):

	for storage in stats["storage_nodes"]:

		if stats["available"] <= 0.0:
			break

		var data: Dictionary = storages[storage]

		# Ein Speicher soll nicht gleichzeitig laden und entladen.
		if data["discharge_power"] > 0.0:
			continue

		var room: float = maxf(0.0, data["capacity"] - data["energy"])
		var max_power := minf(data["max_charge"], room / storage_step)
		var used := minf(stats["available"], max_power)

		data["charge_power"] = used
		stats["charging"] += used
		total_charging_power += used
		stats["available"] = maxf(0.0, stats["available"] - used)


# Alle Stromnetze berechnen, ohne gespeicherte Energie zu veraendern.
func update_power_networks():

	total_production = 0.0
	total_consumption = 0.0
	total_delivered = 0.0
	available_power = 0.0

	total_stored_energy = 0.0
	total_storage_capacity = 0.0
	total_charging_power = 0.0
	total_discharging_power = 0.0

	network_stats.clear()

	# Stromerzeugung berechnen (wie bisher).
	for producer in producers.keys():

		if not is_instance_valid(producer):
			producers.erase(producer)
			continue

		if producer.is_queued_for_deletion():
			producers.erase(producer)
			continue

		var data = producers[producer]
		var network_id = data["network"]
		var output = data["output"]

		ensure_network(network_id)

		network_stats[network_id]["production"] += output
		network_stats[network_id]["available"] += output

		total_production += output

	# Speicher und ihre maximalen Entladeraten pro Netz vormerken.
	for storage in storages.keys():

		if not is_instance_valid(storage):
			storages.erase(storage)
			continue

		if storage.is_queued_for_deletion():
			storages.erase(storage)
			continue

		var data: Dictionary = storages[storage]

		data["charge_power"] = 0.0
		data["discharge_power"] = 0.0

		total_stored_energy += data["energy"]
		total_storage_capacity += data["capacity"]

		var network_id: int = data["network"]

		# Bis zur eindeutigen Zuweisung durch CableManager isoliert bleiben.
		if network_id <= 0:
			continue

		ensure_network(network_id)

		var stats: Dictionary = network_stats[network_id]

		stats["storage_nodes"].append(storage)
		stats["storage_available"] += get_storage_discharge_limit(data)

	# Verbraucher wie bisher: volle Leistung oder keine Leistung.
	# Direkte Erzeugung hat Vorrang, Speicher decken nur Fehlleistung.
	for consumer in consumers.keys():

		if not is_instance_valid(consumer):
			consumers.erase(consumer)
			continue

		if consumer.is_queued_for_deletion():
			consumers.erase(consumer)
			continue

		var data = consumers[consumer]
		var network_id = data["network"]
		var demand: float = data["demand"]

		ensure_network(network_id)

		var stats: Dictionary = network_stats[network_id]

		stats["consumption"] += demand

		total_consumption += demand

		var generated: float = stats["available"]
		var storage_available: float = stats["storage_available"]

		if generated + storage_available >= demand:

			data["powered"] = true

			var direct_power := minf(generated, demand)
			var missing_power := maxf(0.0, demand - direct_power)

			stats["available"] = maxf(0.0, generated - direct_power)

			if missing_power > 0.0:
				plan_discharge(stats, missing_power)

			stats["delivered"] += demand

			total_delivered += demand

		else:
			data["powered"] = false

	# Nach allen Verbrauchern mit verbleibender Erzeugerleistung laden.
	for network_id in network_stats:

		var stats: Dictionary = network_stats[network_id]

		plan_charging(stats)

		available_power += stats["available"]


# Pruefen, ob ein Verbraucher Strom hat
func has_power(consumer: Node2D) -> bool:

	if not consumers.has(consumer):
		return false

	return consumers[consumer]["powered"]


# Freie Leistung eines Stromnetzes
func get_available_power(
	network_id: int = 0
) -> float:

	if not network_stats.has(network_id):
		return 0.0

	return network_stats[network_id]["available"]
