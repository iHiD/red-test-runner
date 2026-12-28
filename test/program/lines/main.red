Red [title: "Lines"]

do %maze.red

walk: func [steps [integer!] /local taken] [
    taken: 0
    loop steps [move  taken: taken + 1]
    taken
]

total: walk 2
turn-left turn-left
if can-move? [total: total + 1]
name: "a^-b\c"
quit/return 3
