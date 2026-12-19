# Gate UI art: the clear card (Gates.draw_card), the Journal "Gates" rows (Gates.draw_list), rank pips and map markers.
#   panel.add_theme_stylebox_override("panel", GateUI.card_style("B"))      # 560 px wide card, any height (nine-patch)
#   row_panel.add_theme_stylebox_override("panel", GateUI.row_style(selected))
#   draw_texture(GateUI.pip("A"), pos)                                      # 28 px rank diamond; "red" = red gate
#   GateUI.marker("S", true)                                                # map marker: 16 px (minimap) or 24 px (true)
# Text goes on the parchment: the header strip is 32 px tall starting 22 px from the top, the body starts at y = 70,
# with 34 px side padding. Row text starts at x = 66 (after the pip slot).
class_name GateUI

const DIR := "res://assets/ui/gate/"
const MAP := "res://assets/ui/map/"
const RANKS := ["E", "D", "C", "B", "A", "S"]
const CARD_BODY := Rect2(34, 70, 492, 216)        # inside the 560 x 320 art; grows with the card
const CARD_HEADER := Rect2(34, 22, 492, 32)

static func card(rank := "E") -> Texture2D:
	return load(DIR + "gate_card_%s.png" % (rank if rank in RANKS else "E"))

static func card_style(rank := "E") -> StyleBoxTexture:
	var s := StyleBoxTexture.new(); s.texture = card(rank)
	s.texture_margin_left = 40; s.texture_margin_right = 40; s.texture_margin_top = 72; s.texture_margin_bottom = 40
	s.content_margin_left = 34; s.content_margin_right = 34; s.content_margin_top = 70; s.content_margin_bottom = 34
	return s

static func row_style(selected := false) -> StyleBoxTexture:
	var s := StyleBoxTexture.new(); s.texture = load(DIR + ("gate_row_selected.png" if selected else "gate_row.png"))
	s.texture_margin_left = 60; s.texture_margin_right = 12; s.texture_margin_top = 10; s.texture_margin_bottom = 10
	s.content_margin_left = 66; s.content_margin_right = 14; s.content_margin_top = 8; s.content_margin_bottom = 8
	return s

static func pip(rank := "E") -> Texture2D:
	var p := DIR + "rank_pip_%s.png" % rank
	return load(p if ResourceLoader.exists(p) else DIR + "rank_pip_E.png")

## Gate break marker. rank "" (or "red") gives the plain red marker; big = 24 px for the world map, else 16 px.
static func marker(rank := "", big := false) -> Texture2D:
	var px := 24 if big else 16
	var p := MAP + "gate_break_%s_%d.png" % [rank, px]
	if rank == "" or rank == "red" or not ResourceLoader.exists(p):
		p = MAP + "gate_break_%d.png" % px
	return load(p)
