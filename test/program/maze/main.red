Red [title: "Maze"]

do %maze.red

move
either can-move? [
    turn-left
] [
    turn-right
]
print "finished"
quit/return 3
