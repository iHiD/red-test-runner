Red [title: "Stdout"]

do %maze.red

greet: func [who [string!]] [
    print ["hi" who]
    length? who
]

print ["got" greet "bo"]
prin "a^-b"
x: probe [1 2]
