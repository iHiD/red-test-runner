Red [
    title: "Interop"
    purpose: "Passes each call of a world's function to the engine, and returns the reply"
]

; Every function here starts with [no-trace], so a runner that traces the program sees none of the interop layer.
interop: context [
    calls: to-red-file get-env "INTEROP_CALLS"

    ; Red can't read from a named pipe, so the test runner connects the replies pipe to stdin.
    ; A program's own `input` or `ask` would take a reply, so both give an empty string here.
    read-line: :ask
    set 'ask func [[no-trace] question [string!]] [prin question copy ""]
    set 'input func [[no-trace]] [copy ""]

    ; Red 0.6.6 can't keep a file open, so each write opens the pipe again.
    ; Events wait here until the next call, or until the program ends.
    pending: make string! 4096

    ; "a<tab>b" becomes "a\tb", so that each field stays on one line of the pipe.
    escape: func [[no-trace] value /local text] [
        text: either string? :value [copy value] [form :value]
        replace/all text "\" "\\"
        replace/all text tab "\t"
        replace/all text newline "\n"
        replace/all text cr "\r"
        text
    ]

    ; Sends an event, such as `interop/event "line_started" [7]`, which gets no reply.
    event: func [[no-trace] name [string!] fields [block!]] [
        append pending #"@"
        append pending name
        foreach field fields [
            append pending tab
            append pending escape :field
        ]
        append pending newline
    ]

    flush: func [[no-trace]] [
        unless empty? pending [
            write/append calls pending
            clear pending
        ]
    ]

    ; Ends the program with this exit code, once every event has been sent.
    finish: func [[no-trace] code [integer!]] [
        flush
        system-quit/return code
    ]
    system-quit: :quit
    set 'quit func [[no-trace] /return status [integer!]] [finish any [status 0]]

    ; Every value in main.red as [position line], filled by `run`.
    slots: copy []

    exec: func [[no-trace] name [string!] line [integer!] args [block!] /local reply value] [
        append pending rejoin [name tab line]
        foreach arg args [repend pending [tab escape :arg]]
        append pending newline
        flush

        reply: any [read-line "" ""]
        value: either value: find reply tab [
            also copy next value clear value
        ] [
            copy ""
        ]
        switch/default reply [
            "ok" [value]
            "done" [finish 0]
        ] [
            finish 1
        ]
    ]

    ; Red keeps no line numbers once code is loaded.
    ; So each use of a world's function in main.red is bound to a copy of the function that knows its line.
    track: func [[no-trace] names [block!] /local taken wrappers name] [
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

    wrap: func [[no-trace] names [block!] line [integer!] /local wrappers spec args] [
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
    line-of: func [[no-trace] code [any-type!] /local matches] [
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

    ; A runner's scripts may replace these two to trace the program and to send its errors.
    evaluate: func [[no-trace] code [block!]] [do code]

    report: func [[no-trace] error [error!] /local text line found] [
        text: form error
        ; The stack names the interop layer's own functions, so it is left out.
        if found: find text "^/*** Stack:" [clear found]
        if error/type = 'syntax [text: first split text newline]
        if line: line-of error/near [append text rejoin ["^/*** Line : " line]]
        flush
        write/append %/dev/stderr append text newline
    ]

    run: func [[no-trace] file [file!] /local source code lines stack walk error] [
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
            walk: func [[no-trace] series [any-block!] lines [block!]] [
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
            evaluate skip code 2
            none
        ]
        if error? error [
            report error
            finish 1
        ]
        finish 0
    ]
]

; A runner can name its own scripts in INTEROP_SCRIPTS, separated by spaces, to load before main.red.
foreach script split any [get-env "INTEROP_SCRIPTS" ""] space [
    unless empty? script [do to-red-file script]
]

interop/exec "program_started" 0 []
