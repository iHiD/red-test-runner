Red [title: "maze"]

; The functions of the world. A program loads them with: do %maze.red
; Each function takes the line of the call with /at, and the last line of this file lets every call in main.red pass its own.

; Moves the character one cell forward.
move: func [/at line [integer!]] [
    interop/exec "move" any [line 0] []
    exit
]

; Turns the character 90 degrees to its left.
turn-left: func [/at line [integer!]] [
    interop/exec "turn_left" any [line 0] []
    exit
]

; Turns the character 90 degrees to its right.
turn-right: func [/at line [integer!]] [
    interop/exec "turn_right" any [line 0] []
    exit
]

; Says whether the cell ahead of the character is free.
can-move?: func [/at line [integer!]] [
    "true" = interop/exec "can_move" any [line 0] []
]

; Says whether the cell to the character's left is free.
can-turn-left?: func [/at line [integer!]] [
    "true" = interop/exec "can_turn_left" any [line 0] []
]

; Says whether the cell to the character's right is free.
can-turn-right?: func [/at line [integer!]] [
    "true" = interop/exec "can_turn_right" any [line 0] []
]

interop/track [move turn-left turn-right can-move? can-turn-left? can-turn-right?]
