extends TestCase

const DAY: float = 20.0 * 60.0


func after_each() -> void:
	Tuning.reload()


## Runs a check for every minute of the in-game day.
func _every_minute(test: Callable) -> void:
	for minute: int in 24 * 60:
		test.call(minute / 60.0)


func test_game_starts_at_eight() -> void:
	near(DayNight.hour(0.0), 8.0, 0.0001, "hour")


func test_a_day_lasts_twenty_minutes() -> void:
	near(DayNight.hour(DAY / 24.0), 9.0, 0.0001, "an hour later")
	near(DayNight.hour(DAY / 2.0), 20.0, 0.0001, "half a day later")
	near(DayNight.hour(DAY), 8.0, 0.0001, "a day later")


func test_midnight_wraps_to_zero() -> void:
	near(DayNight.hour(DAY * 16.0 / 24.0), 0.0, 0.0001, "hour")
	for i: int in 2000:
		var hour: float = DayNight.hour(i * 7.3)
		check(hour >= 0.0 and hour < 24.0, "%f is a real hour" % hour)


func test_time_before_the_start_is_a_real_hour() -> void:
	# Clients draw slightly in the past, so a new game can ask for a time below zero.
	near(DayNight.hour(-DAY / 24.0), 7.0, 0.0001, "hour")


func test_same_clock_shows_the_same_sky() -> void:
	var skies: Array[DayNight] = [DayNight.new(), DayNight.new()]
	for sky: DayNight in skies:
		add_child(sky)
	# One has been running for a while; the other has just joined.
	for i: int in 50:
		skies[0].show_hour(DayNight.hour(i * 11.0))
	for sky: DayNight in skies:
		sky.show_hour(DayNight.hour(777.0))
	equal(skies[0].shown_hour, skies[1].shown_hour, "hour")
	check(skies[0].sun.basis.is_equal_approx(skies[1].sun.basis), "sun is in the same place")
	equal(skies[0].sun.light_energy, skies[1].sun.light_energy, "sunlight")
	for sky: DayNight in skies:
		sky.queue_free()


func test_night_is_never_darker_than_the_minimum() -> void:
	var least: float = Tuning.number("world.night_light")
	check(least > 0.0, "there is a minimum")
	_every_minute(func(hour: float) -> void:
		check(DayLook.at(hour).shade_brightness() >= least - 0.0001, "too dark at %f" % hour))


func test_minimum_can_be_changed() -> void:
	Tuning.override("world.night_light", 0.5)
	near(DayLook.at(0.0).shade_brightness(), 0.5, 0.001, "midnight")


func test_day_is_brighter_than_night() -> void:
	var noon: DayLook = DayLook.at(12.0)
	var midnight: DayLook = DayLook.at(0.0)
	check(noon.shade_brightness() > midnight.shade_brightness() * 1.5, "shade")
	check(noon.sun_energy > midnight.moon_energy * 3.0, "direct light")
	check(noon.sky_top.get_luminance() > midnight.sky_top.get_luminance() * 3.0, "sky")
	equal(noon.stars, 0.0, "no stars at noon")
	near(midnight.stars, 1.0, 0.001, "stars at midnight")


func test_sun_rises_in_the_east_and_sets_in_the_west() -> void:
	check(DayLook.at(6.5).to_sun.x > 0.9, "east in the morning")
	check(DayLook.at(17.5).to_sun.x < -0.9, "west in the evening")
	near(DayLook.at(6.0).to_sun.y, 0.0, 0.0001, "on the horizon at 6:00")
	near(DayLook.at(18.0).to_sun.y, 0.0, 0.0001, "on the horizon at 18:00")
	check(DayLook.at(12.0).to_sun.y > 0.8, "high at noon")


## Light from below would shine through the sea and the undersides of ships.
func test_light_never_comes_from_below() -> void:
	_every_minute(func(hour: float) -> void:
		var look: DayLook = DayLook.at(hour)
		check(look.sun_energy == 0.0 or look.to_sun.y > 0.0, "sun at %f" % hour)
		check(look.moon_energy == 0.0 or look.to_sun.y < 0.0, "moon at %f" % hour))


func test_the_brighter_one_lights_the_water() -> void:
	_every_minute(func(hour: float) -> void:
		var look: DayLook = DayLook.at(hour)
		check(look.to_light().y >= 0.0, "light comes from above at %f" % hour))
	check(DayLook.at(12.0).direct_light().length() > DayLook.at(0.0).direct_light().length() * 3.0, "the sun is brighter than the moon")
	check(DayLook.at(0.0).direct_light().length() > 0.0, "the moon gives light")


func test_says_when_it_changes() -> void:
	var sky: DayNight = DayNight.new()
	var looks: Array[DayLook] = []
	sky.changed.connect(func(look: DayLook) -> void: looks.append(look))
	sky.fixed_hour = 12.0
	add_child(sky)
	equal(looks.size(), 1, "once at the start")
	equal(looks[0].to_sun, DayLook.at(12.0).to_sun, "noon")
	sky.queue_free()


func test_water_colors_the_light() -> void:
	var sky: DayNight = DayNight.new()
	sky.fixed_hour = 12.0
	add_child(sky)
	var look: DayLook = DayLook.at(12.0)
	equal(sky.sun.light_color, look.sun_color, "as it is")
	sky.tint(Color(0.5, 0.8, 1.0))
	near(sky.sun.light_color.r, look.sun_color.r * 0.5, 0.001, "less red")
	sky.show_hour(12.1)
	near(sky.sun.light_color.r, DayLook.at(12.1).sun_color.r * 0.5, 0.001, "still less red later")
	sky.tint(Color.WHITE)
	equal(sky.sun.light_color, DayLook.at(12.1).sun_color, "as it was")
	sky.queue_free()


func test_light_changes_smoothly() -> void:
	_every_minute(func(hour: float) -> void:
		var now: DayLook = DayLook.at(hour)
		var next: DayLook = DayLook.at(fmod(hour + 1.0 / 60.0, 24.0))
		check(absf(now.sun_energy - next.sun_energy) < 0.05, "sunlight at %f" % hour)
		check(absf(now.shade_brightness() - next.shade_brightness()) < 0.02, "shade at %f" % hour)
		check(absf(now.sky_horizon.r - next.sky_horizon.r) < 0.03, "sky color at %f" % hour))
