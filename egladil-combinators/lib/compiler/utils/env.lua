local utils = {}

utils.two_point_one = (helpers.compare_versions(helpers.game_version, '2.1.0') >= 0)

return utils
