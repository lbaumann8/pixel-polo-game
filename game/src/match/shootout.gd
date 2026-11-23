class_name Shootout
extends RefCounted
## The penalty shootout after a level fourth (the Shootout update): the rules, pure logic.
##
## Each side names its takers in order before the first kick: five different men from the field
## players still in the game (never a ROLLED one), the rest sit it out. A coin toss decides who
## kicks first and the sides alternate from there. Five each, finished early once one side can't
## be caught; level after five each, sudden death, round by round, the same five again in the
## same order. MatchFlow runs every kick as a live 5 m penalty (only the taker and the keeper in
## the water, PlaySetup._shootout); SimFinish settles one on GameSim's odds with the same takers
## in the same order.

const ROUNDS := 5

## The kicking order a coach would pick for `t`: all its field players in the game, the five who
## kick first. The best shooter goes first, the closer (an ICE man if there's one among the five,
## else the second best) takes the 5th, the rest in between, best first. The sixth sits it out.
static func order(t: PoloTeam) -> Array:
	var field: Array = t.starters().slice(1).filter(func(p: PoloPlayer): return not p.rolled)
	field.sort_custom(func(a: PoloPlayer, b: PoloPlayer): return rating(a) > rating(b))
	var five: Array = field.slice(0, ROUNDS)
	var spare: Array = field.slice(ROUNDS)
	if five.size() < 3:
		return five + spare
	var closer: PoloPlayer = five[1]
	five.erase(closer)
	five.append(closer)
	return five + spare

## How good a taker he is: his Shooting on the day (the 0-10 the line-up shows, Hot Stars and
## all); his 0-100 rating splits a tie.
static func rating(p: PoloPlayer) -> float:
	return Attributes.play_value(p, "sho") + p.live("shoot") * 0.0001

## The men who kick (the first ROUNDS of `ord`); the rest sit it out.
static func kickers(ord: Array) -> Array:
	return ord.slice(0, mini(ROUNDS, ord.size()))

## Who takes `side`'s next kick, with `taken` kicks already behind it: the five in order, again
## and again in sudden death.
static func taker(ord: Array, taken: int) -> PoloPlayer:
	var k := kickers(ord)
	return null if k.is_empty() else k[taken % k.size()]

## Whose kick it is: `first` (the coin toss's side) when both have taken as many, else the other.
static func turn(taken: Array, first: int) -> int:
	return first if int(taken[0]) == int(taken[1]) else 1 - first

## Is it over at `goals` [side 0, side 1] from `taken` [side 0, side 1] kicks? Inside the five
## once one side can't catch the other with the kicks it has left; past them, at the end of a
## round with one side ahead.
static func decided(goals: Array, taken: Array) -> bool:
	var a := int(goals[0])
	var b := int(goals[1])
	var ka := int(taken[0])
	var kb := int(taken[1])
	if ka >= ROUNDS and kb >= ROUNDS:
		return ka == kb and a != b
	return a + maxi(0, ROUNDS - ka) < b or b + maxi(0, ROUNDS - kb) < a

## What `side`'s next kick means: {win: a goal ends it, his side the winner; lose: a miss ends it,
## the other side the winner}. Both false: the shootout goes on either way.
static func stakes(goals: Array, taken: Array, side: int) -> Dictionary:
	var g := [int(goals[0]), int(goals[1])]
	var k := [int(taken[0]), int(taken[1])]
	k[side] += 1
	var miss := decided(g, k)
	g[side] += 1
	var hit := decided(g, k)
	return {"win": hit and g[side] > g[1 - side], "lose": miss and g[side] - 1 < g[1 - side]}

## The round a side's `taken`-th kick (from 0) is in, from 1.
static func round_of(taken: int) -> int:
	return taken + 1

## Sudden death: past the five.
static func sudden_death(rnd: int) -> bool:
	return rnd > ROUNDS
