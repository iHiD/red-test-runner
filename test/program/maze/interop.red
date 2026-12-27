Red [
    title: "Interop"
    purpose: "Passes each call of a world's function to the engine, and returns the reply"
]

interop: context [
    calls: to-red-file get-env "INTEROP_CALLS"

    ; Red can't read from a named pipe, so the test runner connects the replies pipe to stdin.
    ; A program's own `input` or `ask` would take a reply, so both give an empty string here.
    read-line: :ask
    set 'ask func [question [string!]] [prin question copy ""]
    set 'input does [copy ""]

    ; Every value in main.red as [position line], filled by `run`.
    slots: copy []

    exec: func [name [string!] line [integer!] args [block!] /local message reply value] [
        message: rejoin [name tab line]
        foreach arg args [repend message [tab arg]]
        write/append calls append message newline

        reply: any [read-line "" ""]
        value: either value: find reply tab [
            also copy next value clear value
        ] [
            copy ""
        ]
        switch/default reply [
            "ok" [value]
            "done" [quit/return 0]
        ] [
            quit/return 1
        ]
    ]

    ; Red keeps no line numbers once code is loaded.
    ; So each use of a world's function in main.red is bound to a copy of the function that knows its line.
    track: func [names [block!] /local taken wrappers name] [
        taken: collect [
            foreach [position line] slots [
                if set-word? position/1 [keep to word! position/1]
            ]
        ]
        wrappers: make map! []
        foreach [position line] slots [
            if all [
                any-word? position/1
                not set-word? position/1
                find names name: to word! position/1
                not find taken name
            ] [
                unless wrappers/:line [wrappers/:line: wrap names line]
                position/1: bind position/1 wrappers/:line
            ]
        ]
    ]

    wrap: func [names [block!] line [integer!] /local wrappers spec args] [
        wrappers: make object! collect [
            foreach name names [keep to set-word! name]
            keep none
        ]
        foreach name names [
            spec: spec-of get name
            args: copy/part spec find spec /at
            set in wrappers name func args compose [
                (to path! reduce [name 'at])
                (collect [foreach arg args [if word? arg [keep arg]]])
                (line)
            ]
        ]
        wrappers
    ]

    ; The error's code is a position in main.red, or in the copy of it that a function keeps as its body.
    line-of: func [code [any-type!] /local matches] [
        unless any-block? :code [return none]
        foreach [position line] slots [
            if same? position code [return line]
        ]
        matches: collect [
            foreach [position line] slots [
                if position == code [keep line]
            ]
        ]
        if 1 = length? matches [matches/1]
    ]

    run: func [file [file!] /local source code lines stack walk error text line] [
        error: try/all [
            source: read file
            code: transcode source

            ; The lexer gives the line of each value as it loads it.
            ; `lines` gets the same shape as the code: a line for each value, then a block for what a block, paren, path or map holds.
            lines: copy []
            stack: copy []
            transcode/trace source func [
                event [word!] input [binary! string!] type [word! datatype!] line [integer!] token
                return: [logic!]
            ] [
                switch event [
                    load [append lines line]
                    open [
                        unless type = string! [
                            append lines line
                            append/only stack lines
                            append/only lines lines: copy []
                        ]
                    ]
                    close [
                        unless type = string! [lines: take/last stack]
                    ]
                ]
                true
            ]
            walk: func [series [any-block!] lines [block!]] [
                forall series [
                    unless integer? lines/1 [exit]
                    repend slots [series lines/1]
                    lines: next lines
                    if block? lines/1 [
                        if any-block? series/1 [walk series/1 lines/1]
                        lines: next lines
                    ]
                ]
            ]
            walk code lines

            unless all [code: find code 'Red  block? code/2] [
                cause-error 'syntax 'no-header [file]
            ]
            do skip code 2
            none
        ]
        if error? error [
            text: form error
            if error/type = 'syntax [text: first split text newline]
            if line: line-of error/near [append text rejoin ["^/*** Line : " line]]
            write/append %/dev/stderr append text newline
            quit/return 1
        ]
        quit/return 0
    ]
]

interop/exec "program_started" 0 []
