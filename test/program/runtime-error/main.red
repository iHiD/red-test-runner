Red [title: "Runtime error"]

do %maze.red

share: func [steps [integer!] turns [integer!]] [
    steps / turns
]

walk: func [turns [integer!]] [
    move
    share 4 turns
]

walk 0
