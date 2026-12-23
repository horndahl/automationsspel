// Mark och gräs läser samma värde från det lager som täcker positionen.
uniform sampler2DArray tracks : filter_linear, repeat_disable;
uniform vec3 track_grid;
uniform vec2 track_origin;
uniform vec2 track_extent;

float traffic(vec2 position) {
	vec2 p = position - track_origin;
	if (p.x < 0.0 || p.y < 0.0 || p.x >= track_extent.x || p.y >= track_extent.y) {
		return 0.0;
	}
	vec2 tile = p * (track_grid.x / track_grid.y);
	vec2 uv = (fract(tile) * track_grid.y + 1.0) / (track_grid.y + 2.0);
	float layer = floor(tile.x) + floor(tile.y) * track_grid.z;
	return textureLod(tracks, vec3(uv, layer), 0.0).r;
}
