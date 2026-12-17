extends Node

# ONLY STORES GLOBAL SIGNALS: MUST IDENTIFY WHO IS CALLING THE SIGNAL, 
# AND WHO RECEIVES IT

# Caller: UI -> Receiver: GamePlayer
signal start_game_requested

# Caller: TransitionArea -> Receiver: GamePlayer
signal transition_requested(target_room_path: String, target_spawn_id: StringName)
