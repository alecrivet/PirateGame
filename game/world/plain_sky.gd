class_name PlainSky
extends Node3D
## Simple sunlight and sky, until the day and night cycle replaces it.


func _ready() -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0.0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 150.0
	add_child(sun)
	var sky: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.25, 0.5, 0.85)
	sky.sky_horizon_color = Color(0.7, 0.82, 0.9)
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = Color(0.1, 0.3, 0.4)
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.sky_material = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = sky.sky_horizon_color
	environment.fog_density = 0.0008
	var holder: WorldEnvironment = WorldEnvironment.new()
	holder.environment = environment
	add_child(holder)
