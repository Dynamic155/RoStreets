--!strict
-- What the car physics needs from a physics engine. The game and the tests each supply one.
export type State = {
	position: vector, -- car origin, m
	right: vector,
	up: vector,
	forward: vector,
	velocity: vector, -- at the centre of mass, m/s
	angularVelocity: vector, -- rad/s, positive y turns right
}

export type Body = {
	read: (self: Body) -> State,
	-- Height, grip and extra rolling resistance of the ground at a point. from is a height above it to look down from.
	ground: (self: Body, x: number, z: number, from: number) -> (number, number, number),
	-- Mean force through the centre of mass and torque about it over the coming step, for a body of the sprung mass.
	apply: (self: Body, force: vector, torque: vector) -> (),
	gravity: number,
}

export type Input = {
	throttle: number, -- -1..1, negative reverses
	brake: number,
	handbrake: number,
	burnout: number,
	steer: number, -- -1 full left, 1 full right
}

return {}
