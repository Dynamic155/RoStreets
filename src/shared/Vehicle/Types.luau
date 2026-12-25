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

export type Hit = {
	distance: number,
	point: vector,
	normal: vector,
	groundVelocity: vector,
	grip: number, -- 1 on dry asphalt
	rollingResistance: number, -- added by soft ground
}

export type Body = {
	read: (self: Body) -> State,
	raycast: (self: Body, origin: vector, direction: vector, length: number) -> Hit?,
	-- Total force through the centre of mass and torque about it, held until the next step.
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

export type AssistState = {
	driftIntent: number,
	tractionBrakeRelease: number,
	traction: number,
	antiLock: number,
	corneringBrakes: number,
	driftDrive: number,
	driftGrip: number,
}

return {}
