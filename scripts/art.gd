extends RefCounted

const ATLAS := preload("res://art/atlas.png")
const PHONE := [preload("res://art/backyard_phone.png"), preload("res://art/driveway_phone.png"), preload("res://art/street_phone.png")]
const WIDE := [preload("res://art/backyard_wide.png"), preload("res://art/driveway_wide.png"), preload("res://art/street_wide.png")]
const ICONS := {
	"title":Rect2(2,2,400,144),
	"A":Rect2(406,2,128,128),
	"B":Rect2(2,150,128,128),
	"stick":Rect2(134,150,128,128),
	"thumb":Rect2(266,150,128,128),
	"bronze":Rect2(398,150,64,80),
	"silver":Rect2(466,150,64,80),
	"gold":Rect2(534,150,64,80),
	"burst0":Rect2(2,282,80,80),
	"burst1":Rect2(86,282,80,80),
	"burst2":Rect2(170,282,80,80),
	"bank0":Rect2(254,282,128,72),
	"bank1":Rect2(386,282,128,72),
	"empty":Rect2(518,282,56,40),
	"home":Rect2(578,282,56,40),
	"away":Rect2(2,366,56,40),
}
