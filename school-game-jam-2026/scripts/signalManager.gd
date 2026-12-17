extends Node

# ONLY STORES GLOBAL SIGNALS: MUST IDENTIFY WHO IS CALLING THE SIGNAL, 
# AND WHO RECEIVES IT

# Caller: UI -> Receiver: GamePlayer
signal start_game_requested

# Caller: TransitionArea -> Receiver: GamePlayer
signal transition_requested(target_room_path: String, target_spawn_id: StringName)

# Caller: Player -> Receiver: UI
signal interact_prompt_changed(prompt_text: String)

# Caller: FurnitureProp / Interactable -> Receiver: GamePlayer
signal message_requested(message_text: String)
