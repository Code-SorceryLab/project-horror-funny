class_name ProtoItem
extends Resource
## One inventory item. The 10 items from the design document are .tres files in prototype/items/.

enum Kind { KEY, HEAL, BOOST, WEAPON }

@export var id := ""
@export var display_name := ""
@export_multiline var description := ""       ## shown on the status screen and when examined
@export var icon: Texture2D                     ## 256 px tile
@export var icon_small: Texture2D               ## 64 px tile for the hotbar
@export var kind := Kind.KEY
@export var heal := 0                           ## health points (HEAL)
@export var stress_relief := 0                  ## stress points removed on use
@export var charges := 1                        ## uses before it is gone (HEAL and BOOST)
@export var cooldown := 4.0                     ## seconds before any hotbar slot can be used again (design doc: 3-5 s)
@export var use_text := ""                      ## message on use
